# Local Values - Naming Conventions and Computed Values

locals {
  # NAMING PREFIX PATTERN: <project_name>-<environment>-<resource_type>
  naming_prefix = "${var.project_name}-${var.environment}"

  # RESOURCE NAMES
  resource_group_name = "${local.naming_prefix}-rg"
  vnet_name           = "${local.naming_prefix}-vnet"
  aks_subnet_name     = "${local.naming_prefix}-aks-subnet"
  pod_subnet_name     = "${local.naming_prefix}-pod-subnet"
  cluster_name        = "${local.naming_prefix}-aks"

  # Key Vault requires alphanumeric characters only (no hyphens)
  key_vault_name = replace("${local.naming_prefix}kv", "-", "")

  # Container Registry requires alphanumeric characters only (no hyphens)
  acr_name = replace("${local.naming_prefix}acr", "-", "")

  log_analytics_name = "${local.naming_prefix}-logs"

  # IDENTITY NAMES
  backend_identity_name = "${local.naming_prefix}-backend-identity"
  worker_identity_name  = "${local.naming_prefix}-worker-identity"

  # KUBERNETES NAMESPACES
  k8s_namespace = "platform-demo"

  # KUBERNETES SERVICE ACCOUNTS
  backend_serviceaccount = "backend-sa"
  worker_serviceaccount  = "worker-sa"

  # FEDERATED CREDENTIAL SUBJECTS
  backend_federated_subject = "system:serviceaccount:${local.k8s_namespace}:${local.backend_serviceaccount}"
  worker_federated_subject  = "system:serviceaccount:${local.k8s_namespace}:${local.worker_serviceaccount}"

  # OIDC ISSUER URL (populated from cluster after creation)
  oidc_issuer_url = try(azurerm_kubernetes_cluster.main.oidc_issuer_url, "")

  # TAGS (merged with provided tags)
  common_tags = merge(
    var.tags,
    {
      Environment = var.environment
      Project     = var.project_name
      Cluster     = local.cluster_name
      ManagedBy   = "terraform"
    }
  )
}

# DATA SOURCES

data "azurerm_client_config" "current" {
  # Provides current Azure subscription and tenant context
}
