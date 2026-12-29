# NETWORKING RESOURCES
# VNet, Subnets, and Network Security Configuration for AKS Cluster

# RESOURCE GROUP

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.common_tags
}

# VIRTUAL NETWORK

resource "azurerm_virtual_network" "main" {
  name                = local.vnet_name
  address_space       = var.vnet_address_space
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.common_tags
}

# SUBNETS
# AKS Subnet: For cluster nodes (consumes VNet address space)
resource "azurerm_subnet" "aks" {
  name                 = local.aks_subnet_name
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.aks_subnet_cidr]
}

# Reserved for a future non-overlay node pool. In CNI Overlay mode pods get
# addresses from the overlay CIDR, so nothing is attached to this subnet today.
resource "azurerm_subnet" "pod" {
  name                 = local.pod_subnet_name
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.pod_subnet_cidr]
}
