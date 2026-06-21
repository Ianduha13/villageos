# Cell topology — network, volumes, and the stateful services.
#
# PR2 added the network + volumes. PR3 adds the four stateful containers
# (postgres/redis/minio/ollama) + the one-shot bucket-init helper, all
# digest-pinned (ADR-0008) and CIS-hardened (ADR-0013). The three app
# containers (web/api/worker) join in PR4.

# Single bridge network; containers attach here and resolve each other by
# container name and the short aliases below (ADR-0001, ARCHITECTURE §2).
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

# Pinned images (ADR-0008): the @sha256 digest is the immutable supply-chain pin;
# the human-readable tag is kept in the trailing comment (mirrors the SHA-pinned
# Actions in ci.yml). Resolved 2026-06-21 via `docker buildx imagetools inspect`.
locals {
  images = {
    postgres = "pgvector/pgvector@sha256:131dcf7ff6a900545df8e7e092c270aa8c6db2f2c818e408cb45ec21316b74e6" # pg16
    redis    = "redis@sha256:6ab0b6e7381779332f97b8ca76193e45b0756f38d4c0dcda72dbb3c32061ab99"             # 7-alpine
    minio    = "minio/minio@sha256:14cea493d9a34af32f524e538b8346cf79f3321eff8e708c1e2960462bd8936e"       # RELEASE.2025-09-07T16-13-09Z
    mc       = "minio/mc@sha256:a7fe349ef4bd8521fb8497f55c6042871b2ae640607cf99d9bede5e9bdf11727"          # 9.6
    ollama   = "ollama/ollama@sha256:bfc9c6d53cc6989aa5131a6fde6b162b2802d4d337657f3253b5f69579bddeee"     # latest @ 2026-06-21
  }
}

resource "docker_image" "postgres" {
  name = local.images.postgres
}

resource "docker_image" "redis" {
  name = local.images.redis
}

resource "docker_image" "minio" {
  name = local.images.minio
}

resource "docker_image" "mc" {
  name = local.images.mc
}

resource "docker_image" "ollama" {
  name = local.images.ollama
}

# --- PostgreSQL 16 + pgvector (ADR-0003) -----------------------------------
# Internal-only (no host publish). Runs the DB process as the image's `postgres`
# user: the container starts as root only so the entrypoint can prepare the data
# dir and drop privileges, hence the minimal cap_add set (R11 exception
# documented in ADR-0013). read-only root FS with tmpfs for the runtime paths.
resource "docker_container" "postgres" {
  name    = "${var.project_name}-postgres"
  image   = docker_image.postgres.image_id
  restart = "unless-stopped"

  env = [
    "POSTGRES_DB=${var.postgres_db}",
    "POSTGRES_USER=${var.postgres_user}",
    "POSTGRES_PASSWORD=${var.postgres_password}",
  ]

  networks_advanced {
    name    = docker_network.villageos.name
    aliases = ["postgres"]
  }

  volumes {
    volume_name    = docker_volume.postgres_data.name
    container_path = "/var/lib/postgresql/data"
  }

  healthcheck {
    test     = ["CMD-SHELL", "pg_isready -U ${var.postgres_user} -d ${var.postgres_db}"]
    interval = "10s"
    timeout  = "5s"
    retries  = 5
  }

  capabilities {
    drop = ["ALL"]
    add  = ["CHOWN", "SETGID", "SETUID", "DAC_OVERRIDE", "FOWNER"]
  }
  security_opts = ["no-new-privileges:true"]
  read_only     = true
  tmpfs = {
    "/tmp" = ""
    "/run" = ""
  }
}

# --- Redis 7 (ADR-0004, ephemeral queue) -----------------------------------
# Internal-only. Non-root `redis` user, all caps dropped, read-only root FS.
# No named volume: the queue is intentionally ephemeral (ADR-0004). Redis' work
# dir /data is a tmpfs, so any snapshot is in-memory only and is cleared on
# restart — persistence is effectively off without needing a config override.
resource "docker_container" "redis" {
  name    = "${var.project_name}-redis"
  image   = docker_image.redis.image_id
  restart = "unless-stopped"
  user    = "999:1000"

  networks_advanced {
    name    = docker_network.villageos.name
    aliases = ["redis"]
  }

  healthcheck {
    test     = ["CMD", "redis-cli", "ping"]
    interval = "10s"
    timeout  = "5s"
    retries  = 5
  }

  capabilities {
    drop = ["ALL"]
  }
  security_opts = ["no-new-privileges:true"]
  read_only     = true
  tmpfs = {
    "/tmp"  = ""
    "/data" = ""
  }
}

# --- MinIO (ADR-0005) ------------------------------------------------------
# S3 API (9000) internal-only; console (9001) bound to 127.0.0.1. Credentials
# required. read-only root + tmpfs; data on the named volume.
resource "docker_container" "minio" {
  name    = "${var.project_name}-minio"
  image   = docker_image.minio.image_id
  restart = "unless-stopped"
  command = ["server", "/data", "--console-address", ":${var.minio_console_port}"]

  env = [
    "MINIO_ROOT_USER=${var.minio_root_user}",
    "MINIO_ROOT_PASSWORD=${var.minio_root_password}",
  ]

  networks_advanced {
    name    = docker_network.villageos.name
    aliases = ["minio"]
  }

  volumes {
    volume_name    = docker_volume.minio_data.name
    container_path = "/data"
  }

  # Console only, on loopback. The S3 API (9000) is reachable solely on the
  # villageos-network (no host publish) — ADR-0013.
  ports {
    internal = var.minio_console_port
    external = var.minio_console_port
    ip       = "127.0.0.1"
  }

  # curl ships in the pinned MinIO image (verified); re-verify on any digest
  # bump (ADR-0008/0013) — the dependents in PR4 gate on this healthcheck.
  healthcheck {
    test     = ["CMD", "curl", "-f", "http://localhost:${var.minio_api_port}/minio/health/live"]
    interval = "10s"
    timeout  = "5s"
    retries  = 5
  }

  capabilities {
    drop = ["ALL"]
  }
  security_opts = ["no-new-privileges:true"]
  read_only     = true
  tmpfs = {
    "/tmp" = ""
  }
}

# --- Ollama (ADR-0002) -----------------------------------------------------
# API bound to 127.0.0.1. OLLAMA_HOST=0.0.0.0 so it listens on all interfaces
# inside the container (reachable by the worker over the network and via the
# loopback publish). Models persist on the named volume.
resource "docker_container" "ollama" {
  name    = "${var.project_name}-ollama"
  image   = docker_image.ollama.image_id
  restart = "unless-stopped"

  env = [
    "OLLAMA_HOST=0.0.0.0:${var.ollama_port}",
  ]

  networks_advanced {
    name    = docker_network.villageos.name
    aliases = ["ollama"]
  }

  volumes {
    volume_name    = docker_volume.ollama_models.name
    container_path = "/root/.ollama"
  }

  ports {
    internal = var.ollama_port
    external = var.ollama_port
    ip       = "127.0.0.1"
  }

  healthcheck {
    test     = ["CMD", "ollama", "list"]
    interval = "10s"
    timeout  = "5s"
    retries  = 5
  }

  capabilities {
    drop = ["ALL"]
  }
  security_opts = ["no-new-privileges:true"]
  read_only     = true
  tmpfs = {
    "/tmp" = ""
  }
}

# --- Bucket init (ADR-0012) ------------------------------------------------
# One-shot minio/mc helper: waits for MinIO, then idempotently creates the
# proofs bucket. must_run=false (it exits after the job). HOME=/tmp so mc writes
# its config under the tmpfs (read-only root).
resource "docker_container" "createbucket" {
  name       = "${var.project_name}-createbucket"
  image      = docker_image.mc.image_id
  restart    = "no"
  must_run   = false
  depends_on = [docker_container.minio]

  env = [
    "MINIO_ROOT_USER=${var.minio_root_user}",
    "MINIO_ROOT_PASSWORD=${var.minio_root_password}",
    "HOME=/tmp",
  ]

  entrypoint = ["/bin/sh", "-c"]
  command = [
    "i=0; until mc alias set local http://minio:${var.minio_api_port} \"$MINIO_ROOT_USER\" \"$MINIO_ROOT_PASSWORD\" >/dev/null 2>&1; do i=$((i + 1)); if [ \"$i\" -ge 30 ]; then echo 'minio unreachable after ~60s' >&2; exit 1; fi; echo 'waiting for minio...'; sleep 2; done; mc mb --ignore-existing local/${var.minio_bucket} && echo \"bucket ready: ${var.minio_bucket}\"",
  ]

  networks_advanced {
    name = docker_network.villageos.name
  }

  capabilities {
    drop = ["ALL"]
  }
  security_opts = ["no-new-privileges:true"]
  read_only     = true
  tmpfs = {
    "/tmp" = ""
  }
}
