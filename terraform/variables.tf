variable "environment" {
  description = "Deployment environment: dev, staging, or prod"
  type        = string
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "location" {
  description = "Azure region"
  type        = string
  default     = "eastus2"
}

variable "embedding_model_name" {
  description = "Azure OpenAI embedding model name"
  type        = string
  default     = "text-embedding-3-large"
}

variable "embedding_model_version" {
  description = "Azure OpenAI embedding model version"
  type        = string
}

variable "chat_model_name" {
  description = "Azure OpenAI chat model name"
  type        = string
  default     = "gpt-5.6-sol"
}

variable "chat_model_version" {
  description = "Azure OpenAI chat model version"
  type        = string
}

variable "search_location" {
  description = "Azure region for the Azure AI Search service"
  type        = string
  default     = "eastus"
}

variable "name_suffix" {
  description = "Optional 3-6 character suffix (lowercase letters/digits) appended to globally unique Azure names (storage, Key Vault, ACR, OpenAI, Search). Set it when you deploy your own copy so your names don't collide with anyone else's. Empty keeps the base names."
  type        = string
  default     = ""
  validation {
    condition     = var.name_suffix == "" || can(regex("^[a-z0-9]{3,6}$", var.name_suffix))
    error_message = "name_suffix must be empty or 3-6 lowercase letters/digits, e.g. \"jd42\"."
  }
}

variable "chat_deployment_name" {
  description = "Deployment name for the chat model (what the RAG code calls)"
  type        = string
  default     = "gpt-5-6-sol"
}
