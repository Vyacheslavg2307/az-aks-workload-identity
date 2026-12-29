# Terraform Variables - No Defaults (Explicit Configuration Required)

variable "project_name" {
  description = "Project name (used as primary naming prefix)"
  type        = string
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
}

variable "location" {
  description = "Azure region for resource deployment"
  type        = string
}

variable "subscription_id" {
  description = "Azure subscription ID"
  type        = string
  sensitive   = true
}

variable "tenant_id" {
  description = "Azure AD tenant ID"
  type        = string
  sensitive   = true
}

# NETWORKING VARIABLES

variable "vnet_address_space" {
  description = "Virtual Network address space (CIDR)"
  type        = list(string)
}

variable "aks_subnet_cidr" {
  description = "AKS node subnet CIDR"
  type        = string
}

variable "pod_subnet_cidr" {
  description = "CIDR of the reserved pod subnet (unused while the cluster runs CNI Overlay)"
  type        = string
}

variable "service_cidr" {
  description = "Kubernetes service CIDR"
  type        = string
}

variable "dns_service_ip" {
  description = "Kubernetes DNS service IP"
  type        = string
}

# AKS CLUSTER VARIABLES

variable "aks_kubernetes_version" {
  description = "Kubernetes version for AKS cluster"
  type        = string
}

variable "aks_node_count" {
  description = "Initial number of nodes in default node pool"
  type        = number
}

variable "aks_vm_size" {
  description = "VM size for AKS nodes"
  type        = string
}

variable "aks_enable_workload_identity" {
  description = "Enable Workload Identity for the cluster"
  type        = bool
}

variable "aks_enable_oidc_issuer" {
  description = "Enable OIDC issuer for federated credentials"
  type        = bool
}

variable "aks_network_policy" {
  description = "Network policy engine (azure or calico)"
  type        = string
}

# KEY VAULT VARIABLES

variable "keyvault_sku" {
  description = "Key Vault SKU (standard or premium)"
  type        = string
}

variable "keyvault_soft_delete_retention_days" {
  description = "Soft delete retention in days"
  type        = number
}

# MONITORING VARIABLES

variable "log_analytics_sku" {
  description = "Log Analytics workspace SKU"
  type        = string
}

variable "log_analytics_retention_days" {
  description = "Log Analytics retention in days"
  type        = number
}

# TAGGING VARIABLES

variable "tags" {
  description = "Common tags applied to all resources"
  type        = map(string)
}
