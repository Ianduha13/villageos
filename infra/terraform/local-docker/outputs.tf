# Service URLs surfaced after apply (AC-T5). Static — computed from the port
# variables — so they are known without inspecting running containers. web/api
# are host-published; the MinIO console and Ollama are bound to loopback
# (127.0.0.1) per the exposure policy (ADR-0013).

output "web_url" {
  description = "Web UI URL (host-published)."
  value       = "http://localhost:${var.web_port}"
}

output "api_url" {
  description = "API URL (host-published)."
  value       = "http://localhost:${var.api_port}"
}

output "minio_console_url" {
  description = "MinIO console URL (bound to 127.0.0.1)."
  value       = "http://127.0.0.1:${var.minio_console_port}"
}

output "ollama_url" {
  description = "Ollama API URL (bound to 127.0.0.1)."
  value       = "http://127.0.0.1:${var.ollama_port}"
}
