# MANAGED IDENTITIES AND FEDERATED CREDENTIALS
# User-assigned managed identities for workload identity federation

# BACKEND MANAGED IDENTITY

resource "azurerm_user_assigned_identity" "backend" {
  name                = local.backend_identity_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags
}

# WORKER MANAGED IDENTITY

resource "azurerm_user_assigned_identity" "worker" {
  name                = local.worker_identity_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags
}

# FEDERATED IDENTITY CREDENTIALS
/*
  FEDERATED CREDENTIAL:
  This object links two pieces together:
  1. Kubernetes ServiceAccount (issuer, subject)
  2. Azure Managed Identity (target)

  When a pod using backend-sa requests an access token:
  - Pod generates OIDC token signed by cluster's OIDC provider
  - Token contains: issuer (cluster OIDC URL) + subject (namespace/sa)
  - Azure validates token against federated credential
  - If valid, pod receives managed identity's credentials
  - Pod can now access Key Vault, storage, etc.

  WHY SEPARATE FROM MANAGED IDENTITY:
  - Managed identity = WHO (the identity)
  - Federated credential = HOW (which K8s SA can use it)
  - You can have multiple federated credentials per managed identity
  - Example: backend identity could be used by both backend-sa and api-sa
  - This separation enables enterprise scenarios with complex trust models

  COMPARISON WITH AWS IRSA:
  AWS IRSA:
    - One step: Service account annotation points to IAM role ARN
    - IAM role has trust policy: "allow tokens from this cluster/namespace/sa"
    - More implicit, fewer objects

  Azure Workload Identity:
    - Two steps: Managed identity + federated credential
    - More explicit separation of concerns
    - Federation object makes the relationship visible
    - Better for auditability

  COMPARISON WITH GCP WORKLOAD IDENTITY:
  GCP:
    - Service account with direct "iam.workloadIdentityUser" binding
    - Uses Kubernetes WI pod binding (similar concept to federated credential)
    - Also separated but uses different naming/concepts
*/

resource "azurerm_federated_identity_credential" "backend" {
  name                = "backend-federated-credential"
  resource_group_name = azurerm_resource_group.main.name
  parent_id           = azurerm_user_assigned_identity.backend.id

  audience = ["api://AzureADTokenExchange"]
  issuer   = local.oidc_issuer_url
  subject  = local.backend_federated_subject
}

resource "azurerm_federated_identity_credential" "worker" {
  name                = "worker-federated-credential"
  resource_group_name = azurerm_resource_group.main.name
  parent_id           = azurerm_user_assigned_identity.worker.id

  audience = ["api://AzureADTokenExchange"]
  issuer   = local.oidc_issuer_url
  subject  = local.worker_federated_subject
}
