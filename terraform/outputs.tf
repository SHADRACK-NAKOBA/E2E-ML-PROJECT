output "workspace_name" {
  value = module.workspace.workspace_name
}

output "acr_login_server" {
  value = module.workspace.acr_login_server
}

output "key_vault_uri" {
  value = module.workspace.key_vault_uri
}

# Values the lab steps and scripts/lab_env.sh read with `terraform output -raw <name>`.
output "resource_group_name" {
  value = azurerm_resource_group.nakoba.name
}

output "storage_account_name" {
  value = module.workspace.storage_account_name
}

output "acr_name" {
  value = module.workspace.acr_name
}

output "endpoint_identity_id" {
  value = module.identity.endpoint_identity_id
}

output "openai_endpoint" {
  value = module.ai.openai_endpoint
}

output "search_endpoint" {
  value = module.ai.search_endpoint
}

output "embedding_deployment_name" {
  value = module.ai.embedding_deployment_name
}

output "chat_deployment_name" {
  value = module.ai.chat_deployment_name
}
