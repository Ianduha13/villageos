# Input variables for the local-docker module.
#
# Secrets policy (DEVELOPMENT_PLAN §6, plan §5.2): passwords carry NO default —
# they must be supplied via the git-ignored terraform.tfvars (see
# terraform.tfvars.example). The dev values shipped in the example file are a
# documented POC convenience, never a hardcoded credential in source.
#
# Ports, network name, bucket and retain_volumes default to the fixed Appendix-A
# constants; override only intentionally. Image refs/digests are NOT variables —
# they live as locals in main.tf (pinned in code, not user-tunable; ADR-0008).

# --- Identity -------------------------------------------------------------

variable "project_name" {
  description = "Logical project identifier; used as the prefix for container names (e.g. \"<name>-api\") when containers are added in PR3/PR4. The network name comes from network_name; volume names are fixed per Appendix A."
  type        = string
  default     = "villageos"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]*$", var.project_name))
    error_message = "project_name must start with a lowercase letter and contain only lowercase letters, digits and hyphens."
  }
}

# --- PostgreSQL -----------------------------------------------------------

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

  validation {
    condition     = length(var.postgres_password) > 0
    error_message = "postgres_password must not be empty."
  }
}

# --- MinIO ----------------------------------------------------------------

variable "minio_root_user" {
  description = "MinIO root user."
  type        = string
  default     = "village"
}

variable "minio_root_password" {
  description = "MinIO root password. Supplied via terraform.tfvars (no default — see secrets policy above)."
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.minio_root_password) > 0
    error_message = "minio_root_password must not be empty."
  }
}

variable "minio_bucket" {
  description = "MinIO bucket created for proof artifacts (ADR-0005/0012)."
  type        = string
  default     = "proofs"
}

# --- LLM / inference ------------------------------------------------------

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

# --- Network --------------------------------------------------------------

variable "network_name" {
  description = "Name of the single bridge network all containers attach to."
  type        = string
  default     = "villageos-network"
}

# --- Ports (Appendix A — host/in-network) ---------------------------------

variable "web_port" {
  description = "Host port published for the web UI."
  type        = number
  default     = 3000

  validation {
    condition     = var.web_port > 0 && var.web_port < 65536
    error_message = "web_port must be between 1 and 65535."
  }
}

variable "api_port" {
  description = "Host port published for the API."
  type        = number
  default     = 8080

  validation {
    condition     = var.api_port > 0 && var.api_port < 65536
    error_message = "api_port must be between 1 and 65535."
  }
}

variable "minio_api_port" {
  description = "MinIO S3 API port (in-network only; not host-published)."
  type        = number
  default     = 9000

  validation {
    condition     = var.minio_api_port > 0 && var.minio_api_port < 65536
    error_message = "minio_api_port must be between 1 and 65535."
  }
}

variable "minio_console_port" {
  description = "MinIO console port (bound to 127.0.0.1)."
  type        = number
  default     = 9001

  validation {
    condition     = var.minio_console_port > 0 && var.minio_console_port < 65536
    error_message = "minio_console_port must be between 1 and 65535."
  }
}

variable "ollama_port" {
  description = "Ollama API port (bound to 127.0.0.1)."
  type        = number
  default     = 11434

  validation {
    condition     = var.ollama_port > 0 && var.ollama_port < 65536
    error_message = "ollama_port must be between 1 and 65535."
  }
}

variable "postgres_port" {
  description = "PostgreSQL port (in-network only; not host-published)."
  type        = number
  default     = 5432

  validation {
    condition     = var.postgres_port > 0 && var.postgres_port < 65536
    error_message = "postgres_port must be between 1 and 65535."
  }
}

variable "redis_port" {
  description = "Redis port (in-network only; not host-published)."
  type        = number
  default     = 6379

  validation {
    condition     = var.redis_port > 0 && var.redis_port < 65536
    error_message = "redis_port must be between 1 and 65535."
  }
}

# --- Lifecycle ------------------------------------------------------------

variable "retain_volumes" {
  description = <<-EOT
    Whether named volumes should survive teardown. Default false: `make infra-down`
    (terraform destroy) removes the volumes and their data (ADR-0010). The Docker
    provider has no per-resource destroy-retention attribute and `prevent_destroy`
    cannot be variable-driven, so when set true this flag is honored operationally
    by the teardown flow (the destroy script detaches the volumes from state before
    destroying — wired in PR6). Restart always preserves data (AC-T4).
  EOT
  type        = bool
  default     = false
}
