# Cell topology — network and stateful volumes.
#
# PR2 scope: the single bridge network and the three named volumes. The seven
# service containers + the one-shot bucket-init helper join this network and
# mount these volumes in PR3/PR4, where the pinned image refs/digests are added
# as locals here (ADR-0008).

# Single bridge network; containers attach here and resolve each other by
# container name (service discovery by name — ADR-0001, ARCHITECTURE §2).
resource "docker_network" "villageos" {
  name   = var.network_name
  driver = "bridge"
}

# Named volumes for stateful services. Data persists across container restarts
# (AC-T4); `terraform destroy` removes them by default (ADR-0010 / retain_volumes).
resource "docker_volume" "postgres_data" {
  name = "postgres_data"
}

resource "docker_volume" "minio_data" {
  name = "minio_data"
}

resource "docker_volume" "ollama_models" {
  name = "ollama_models"
}
