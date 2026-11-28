output "openai_account_id" {
  description = "Resource ID of the Azure OpenAI account"
  value       = azurerm_cognitive_account.openai.id
}

output "search_service_id" {
  description = "Resource ID of the Azure AI Search service"
  value       = azurerm_search_service.rag.id
}

output "openai_endpoint" {
  description = "Azure OpenAI endpoint URL"
  value       = azurerm_cognitive_account.openai.endpoint
}

output "search_endpoint" {
  description = "Azure AI Search endpoint URL"
  value       = "https://${azurerm_search_service.rag.name}.search.windows.net"
}

output "embedding_deployment_name" {
  value = azurerm_cognitive_deployment.embedding.name
}

output "chat_deployment_name" {
  value = azurerm_cognitive_deployment.chat.name
}
