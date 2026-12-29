# AKS Workload Identity with Azure Key Vault

Terraform and Kubernetes manifests for an AKS cluster where pods read Azure Key Vault secrets through Workload Identity (OIDC federation), with no static credentials and no Kubernetes `Secret` objects.

## Overview

Two demo workloads, `backend` and `worker`, run in the same namespace. Each has its own ServiceAccount, its own managed identity, and read access to exactly one Key Vault secret. The project shows how to:

- authenticate pods to Azure without storing a client secret anywhere;
- scope Key Vault access per secret instead of per vault, so a compromised pod cannot read another workload's secret;
- deliver secrets as mounted files through the Secrets Store CSI Driver.

## Key features

- **AKS** with the OIDC issuer and Workload Identity enabled, Azure CNI Overlay and Azure network policy
- **One user-assigned identity per workload**, federated to a single ServiceAccount
- **Per-secret RBAC**: `Key Vault Secrets User` is assigned on the secret, not on the vault
- **Generated demo secrets**: values come from `random_password`, none are in the code
- **Azure Container Registry** with the admin account disabled; the kubelet identity holds `AcrPull`
- **Container Insights** backed by a Log Analytics workspace
- **Non-root workloads** in a namespace enforcing the `baseline` Pod Security Standard

## Technology stack

| Area | Technology |
|---|---|
| Infrastructure as code | Terraform >= 1.5, `azurerm` ~> 3.84, `kubernetes` ~> 2.25, `random` ~> 3.6 |
| Platform | Azure Kubernetes Service, Key Vault, Container Registry, Log Analytics |
| Identity | Microsoft Entra Workload Identity, user-assigned managed identities |
| Secret delivery | Secrets Store CSI Driver with the Azure provider (Helm) |

## Architecture

```mermaid
flowchart LR
  subgraph AKS["AKS · namespace platform-demo"]
    B["backend pod<br/>backend-sa"]
    W["worker pod<br/>worker-sa"]
  end
  B -- "federated token" --> BI["backend identity"]
  W -- "federated token" --> WI["worker identity"]
  subgraph KV["Key Vault"]
    S1["backend-db-password"]
    S2["worker-api-key"]
  end
  BI -- "Secrets User" --> S1
  WI -- "Secrets User" --> S2
```

1. AKS issues a signed OIDC token for the pod's ServiceAccount.
2. The CSI driver's Azure provider exchanges that token with Microsoft Entra ID for an access token of the federated managed identity.
3. Key Vault checks the identity's role assignment on the requested secret.
4. The value is mounted read-only under `/mnt/secrets`.

### Project structure

```
.
├── terraform/
│   ├── aks.tf             # Cluster, namespace, AcrPull assignment
│   ├── identity.tf        # Managed identities and federated credentials
│   ├── keyvault.tf        # Vault, demo secrets, per-secret RBAC
│   ├── network.tf         # Resource group, VNet, subnets
│   ├── acr.tf, monitoring.tf
│   ├── providers.tf, variables.tf, locals.tf, outputs.tf
│   ├── terraform.tfvars.example
│   └── backend.hcl.example
└── k8s/                   # ServiceAccounts, SecretProviderClasses, Deployments
```

## Prerequisites

- An Azure subscription where you can create resources and role assignments (for example Owner)
- An existing storage account and container for Terraform state
- Azure CLI, Terraform >= 1.5, `kubectl`, Helm 3, `envsubst` (GNU gettext)

## Installation

### 1. Configure

```bash
az login
cd terraform
cp terraform.tfvars.example terraform.tfvars
cp backend.hcl.example backend.hcl
```

Edit both files. They are git-ignored.

### 2. Provision the infrastructure

```bash
terraform init -backend-config=backend.hcl
terraform plan -out=tfplan
terraform apply tfplan
```

This creates billable resources: two AKS nodes, a container registry and a Log Analytics workspace.

### 3. Connect to the cluster

```bash
export RESOURCE_GROUP=$(terraform output -raw resource_group_name)
export CLUSTER_NAME=$(terraform output -raw cluster_name)
export KEY_VAULT_NAME=$(terraform output -raw key_vault_name)
export BACKEND_IDENTITY_CLIENT_ID=$(terraform output -raw backend_identity_id)
export WORKER_IDENTITY_CLIENT_ID=$(terraform output -raw worker_identity_id)
export TENANT_ID=$(az account show --query tenantId -o tsv)

az aks get-credentials --resource-group "$RESOURCE_GROUP" --name "$CLUSTER_NAME"
```

### 4. Install the Secrets Store CSI Driver

```bash
helm install csi-secrets-store csi-secrets-store-provider-azure \
  --repo https://azure.github.io/secrets-store-csi-driver-provider-azure/charts \
  --namespace kube-system

kubectl get pods -n kube-system -l app=secrets-store-csi-driver
```

### 5. Deploy the workloads

```bash
cd ../k8s
for file in *-serviceaccount.yaml *-secretproviderclass.yaml *-deployment.yaml; do
  envsubst < "$file" | kubectl apply -f -
done
```

## Configuration

Every variable is set in `terraform.tfvars`; none has a default.

| Variable | Example | Description |
|---|---|---|
| `project_name`, `environment` | `example-platform`, `dev` | Name prefix. At most 22 characters combined without hyphens, because the Key Vault name is limited to 24. Key Vault and ACR names must be globally unique |
| `location` | `eastus` | Azure region |
| `subscription_id`, `tenant_id` | GUIDs | Target subscription and tenant |
| `vnet_address_space` | `["10.0.0.0/16"]` | VNet range |
| `aks_subnet_cidr` | `10.0.1.0/24` | Node subnet |
| `pod_subnet_cidr` | `10.0.2.0/24` | Reserved subnet, unused in CNI Overlay mode |
| `service_cidr`, `dns_service_ip` | `172.20.0.0/16`, `172.20.0.10` | Kubernetes service range and DNS IP |
| `aks_kubernetes_version` | `1.34` | Must be offered in your region: `az aks get-versions -l <region>` |
| `aks_node_count`, `aks_vm_size` | `2`, `Standard_D2as_v7` | Default node pool |
| `aks_enable_workload_identity`, `aks_enable_oidc_issuer` | `true` | Both are required by this project |
| `aks_network_policy` | `azure` | `azure` or `calico` |
| `keyvault_sku`, `keyvault_soft_delete_retention_days` | `standard`, `7` | Key Vault settings |
| `log_analytics_sku`, `log_analytics_retention_days` | `PerGB2018`, `30` | Log Analytics settings |
| `tags` | map | Extra tags |

The manifests use these placeholders, filled in by `envsubst`: `TENANT_ID`, `KEY_VAULT_NAME`, `BACKEND_IDENTITY_CLIENT_ID`, `WORKER_IDENTITY_CLIENT_ID`.

## Usage examples

Check that each workload sees its own secret:

```bash
kubectl logs -n platform-demo deploy/backend
kubectl exec -n platform-demo deploy/worker -- ls /mnt/secrets
```

Check the federation and the role assignments:

```bash
az identity federated-credential list \
  --identity-name <project>-<environment>-backend-identity \
  --resource-group "$RESOURCE_GROUP" -o table

az role assignment list --all --assignee "$BACKEND_IDENTITY_CLIENT_ID" -o table
```

To test the isolation, change `objectName` in `worker-secretproviderclass.yaml` to `backend-db-password`, re-apply it and restart the worker. The mount should be denied by Key Vault, and the pod events show the reason:

```bash
kubectl describe pod -n platform-demo -l app=worker
```

### Example output

`kubectl logs` for the backend. The pod reports the size of the secret, never its value:

```
Backend Pod Started
================================
ServiceAccount: backend-sa
Mounted Secrets Directory:
...
Database Password (from Key Vault): 32 bytes
```

## Cleanup

```bash
kubectl delete namespace platform-demo
cd ../terraform && terraform destroy
```

`terraform destroy` deletes the cluster, the vault and the registry, and purges the soft-deleted vault. Check the active subscription first.

## Validation status

- `terraform fmt` and `terraform validate` pass.
- All six manifests pass `kubeconform -strict`, including the `SecretProviderClass` CRD schema.
- The backend container script was run locally as UID 1000 with a dummy secret file.
- An earlier revision of this stack was deployed to Azure. The current revision (generated secrets, no secret values in logs) has not been re-applied to a live subscription.

## Known limitations

- **Terraform state contains the demo secrets and the cluster kubeconfig.** Restrict access to the state backend.
- The cluster API server, Key Vault and registry have public endpoints, and Key Vault purge protection is off so that the environment can be torn down.
- The local AKS admin account is enabled, because the `kubernetes` provider uses it to create the namespace.

## Roadmap

- Private cluster, and private endpoints for Key Vault and ACR
- Entra ID integration for cluster access, with local accounts disabled
- Purge protection and secret rotation
- Upgrade to `azurerm` 4.x
- CI pipeline for formatting, validation and policy scanning
