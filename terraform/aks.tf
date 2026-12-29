# AKS CLUSTER CONFIGURATION
# Kubernetes cluster with Workload Identity and CNI Overlay

resource "azurerm_kubernetes_cluster" "main" {
  name                = local.cluster_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  dns_prefix          = local.cluster_name
  kubernetes_version  = var.aks_kubernetes_version

  # DEFAULT NODE POOL with CNI Overlay
  default_node_pool {
    name                        = "default"
    node_count                  = var.aks_node_count
    vm_size                     = var.aks_vm_size
    vnet_subnet_id              = azurerm_subnet.aks.id
    temporary_name_for_rotation = "tmpnodepool"
  }

  # NETWORK CONFIGURATION
  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = "overlay" # CNI Overlay mode
    network_policy      = var.aks_network_policy
    service_cidr        = var.service_cidr
    dns_service_ip      = var.dns_service_ip
  }

  # WORKLOAD IDENTITY CONFIGURATION
  workload_identity_enabled = var.aks_enable_workload_identity
  oidc_issuer_enabled       = var.aks_enable_oidc_issuer

  # MANAGED IDENTITY & RBAC
  identity {
    type = "SystemAssigned"
  }

  role_based_access_control_enabled = true

  # MONITORING
  monitor_metrics {
    annotations_allowed = null
    labels_allowed      = null
  }

  oms_agent {
    log_analytics_workspace_id      = azurerm_log_analytics_workspace.main.id
    msi_auth_for_monitoring_enabled = true
  }

  tags = local.common_tags

  depends_on = [
    azurerm_subnet.aks,
    azurerm_subnet.pod
  ]
}

# KUBERNETES NAMESPACE

resource "kubernetes_namespace" "platform_demo" {
  metadata {
    name = local.k8s_namespace
    labels = {
      "pod-security.kubernetes.io/enforce" = "baseline"
    }
  }

  depends_on = [azurerm_kubernetes_cluster.main]
}

# ACR pull permissions for the cluster (for deploying images)
resource "azurerm_role_assignment" "aks_acr_pull" {
  scope                = azurerm_container_registry.main.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_kubernetes_cluster.main.kubelet_identity[0].object_id
}
