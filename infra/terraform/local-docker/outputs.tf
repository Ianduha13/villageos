# Service URLs surfaced after apply (AC-T5). Static — computed from the port
# variables — so they are known without inspecting running containers. All four
# are published on the host loopback (127.0.0.1) per the exposure policy
# (ADR-0013); `localhost` resolves there for web/api.

output "web_url" {
  description = "Web UI URL (host loopback, 127.0.0.1)."
  value       = "http://localhost:${var.web_port}"
}

output "api_url" {
  description = "API URL (host loopback, 127.0.0.1)."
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
