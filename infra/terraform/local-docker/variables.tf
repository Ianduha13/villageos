# Input variables for the local-docker module.
#
# Scope note (PR1): this is the minimal skeleton — only the credential/model
# inputs that terraform.tfvars.example already references. The remaining inputs
# (network name, bucket, the seven port variables, retain_volumes) plus their
# validation blocks are added in PR2 alongside the network, volumes and outputs.
#
# Secrets policy (DEVELOPMENT_PLAN §6, plan §5.2): passwords carry NO default —
# they must be supplied via the git-ignored terraform.tfvars (see
# terraform.tfvars.example). The dev values shipped in the example file are a
# documented POC convenience, never a hardcoded credential in source.

variable "project_name" {
  description = "Name prefix for Docker resources (containers, network, volumes)."
  type        = string
  default     = "villageos"
}

variable "postgres_db" {
  description = "PostgreSQL database name."
  type        = string
  default     = "villageos"
}

variable "postgres_user" {
  description = "PostgreSQL role name."
  type        = string
  default     = "village"
}

variable "postgres_password" {
  description = "PostgreSQL password. Supplied via terraform.tfvars (no default — see secrets policy above)."
  type        = string
  sensitive   = true
}

variable "minio_root_user" {
  description = "MinIO root user."
  type        = string
  default     = "village"
}

variable "minio_root_password" {
  description = "MinIO root password. Supplied via terraform.tfvars (no default — see secrets policy above)."
  type        = string
  sensitive   = true
}

variable "llm_chat_model" {
  description = "Ollama chat model to pull and serve."
  type        = string
  default     = "llama3.2"
}

variable "llm_embedding_model" {
  description = "Ollama embedding model to pull and serve."
  type        = string
  default     = "nomic-embed-text"
}
