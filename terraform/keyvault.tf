# KEY VAULT RESOURCES
# Azure Key Vault for storing secrets and RBAC assignments for managed identities

resource "azurerm_key_vault" "main" {
  name                = local.key_vault_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = var.keyvault_sku

  # Enable RBAC for managed identity access (instead of access policies)
  enable_rbac_authorization  = true
  enabled_for_deployment     = true
  purge_protection_enabled   = false
  soft_delete_retention_days = var.keyvault_soft_delete_retention_days

  tags = local.common_tags
}

# SECRETS

resource "azurerm_role_assignment" "current_kv_secrets_officer" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

# Generated demo values. They are stored in Terraform state, so the state
# backend must be access-controlled.
resource "random_password" "backend_db_password" {
  length = 32
}

resource "random_password" "worker_api_key" {
  length  = 48
  special = false
}

resource "azurerm_key_vault_secret" "backend_db_password" {
  name         = "backend-db-password"
  value        = random_password.backend_db_password.result
  key_vault_id = azurerm_key_vault.main.id

  depends_on = [azurerm_role_assignment.current_kv_secrets_officer]
}

resource "azurerm_key_vault_secret" "worker_api_key" {
  name         = "worker-api-key"
  value        = random_password.worker_api_key.result
  key_vault_id = azurerm_key_vault.main.id

  depends_on = [azurerm_role_assignment.current_kv_secrets_officer]
}

# RBAC ASSIGNMENTS - Grant Managed Identities Access to Key Vault
/*
  LEAST PRIVILEGE PRINCIPLE:
  - backend identity can only read "backend-db-password" secret
  - worker identity can only read "worker-api-key" secret
  - Neither can read the other's secret
  - This prevents lateral movement in case of pod compromise

  We use the "Key Vault Secrets User" role which grants:
  - GET permissions on secrets
  - LIST permissions on secrets
  - No DELETE, CREATE, UPDATE, or PURGE permissions
*/

resource "azurerm_role_assignment" "backend_kv_reader" {
  scope                = azurerm_key_vault_secret.backend_db_password.resource_versionless_id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.backend.principal_id
}

resource "azurerm_role_assignment" "worker_kv_reader" {
  scope                = azurerm_key_vault_secret.worker_api_key.resource_versionless_id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.worker.principal_id
}
