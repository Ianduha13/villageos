# VillageOS Cell

> Turn fragmented conversation into verifiable coordination objects and measurable coordination signals.

**VillageOS Cell** is a minimal, **local-first**, **cloud-optional**, **cluster-ready** proof of
concept (POC) for VillageOS — an experimental coordination infrastructure. It validates a single
core thesis:

> Claims + Proofs + AI Steward can make collective coordination **visible, measurable, and actionable**.

The entire cell is provisioned with **Terraform as the primary infrastructure orchestration layer**
(not Docker Compose), so the same architecture can later migrate from local Docker to Kubernetes
(k3s, kind, k3d) or the cloud.

The POC proves one vertical slice end to end:

```text
Claim → Proof → AI Steward → Metrics → Dashboard → Export
```

---

## Table of Contents

- [Why VillageOS](#why-villageos)
- [Architecture at a Glance](#architecture-at-a-glance)
- [System Requirements](#system-requirements)
- [Directory Structure](#directory-structure)
- [Setup & Installation](#setup--installation)
- [Service URLs](#service-urls)
- [Usage Walkthrough](#usage-walkthrough)
- [Make Targets](#make-targets)
- [Next Steps: Kubernetes / k3s](#next-steps-kubernetes--k3s)
- [Commit Conventions](#commit-conventions)
- [Additional Documentation](#additional-documentation)

---

## Why VillageOS

As artificial intelligence becomes abundant, intelligence stops being the main bottleneck. The next
bottlenecks are **trust, coordination, collective decision making, governance, and stewardship**.

VillageOS is a research platform for testing this transition:

```text
Intelligence → Trust → Coordination → Stewardship → More Life
```

VillageOS Cell is the smallest possible technical proof of that thesis: a running system where a
community can record **claims** (needs, observations, proposals…), back them with **proofs**, let an
**AI Steward** summarize and suggest next actions, and watch coordination capacity emerge as
**metrics** — all on a laptop.

---

## Architecture at a Glance

```text
VillageOS Cell
│
├── Interface
│   └── web                  (Next.js Shadcn UI / tailwind UI)
│
├── Core
│   ├── api                  (Node.js REST backend + domain logic)
│   ├── postgres + pgvector  (canonical state + embeddings)
│   └── event_log            (events table = coordination ledger)
│
├── Evidence
│   └── minio                (object storage for proof artifacts)
│
├── Coordination Intelligence
│   ├── redis                (AI job queue)
│   ├── ai-steward-worker    (async worker)
│   └── ollama               (local LLM inference)
│
└── Metrics
    ├── dashboard            (cards + CCI-v0)
    └── export               (JSON / CSV)
```

See [ARCHITECTURE.md](./ARCHITECTURE.md) for detailed diagrams and design decisions.

---

## System Requirements

| Requirement   | Version / Notes                                                                     |
| ------------- | ----------------------------------------------------------------------------------- |
| Docker Engine | Running locally; provides the runtime for all services                              |
| Terraform     | `>= 1.7.0` (uses the `kreuzwerker/docker` provider `~> 3.0`)                        |
| GNU Make      | Wraps the Terraform and helper commands                                             |
| Node.js       | 20+ (only needed if running `web`/`api`/`worker` outside containers)                |
| Disk          | Enough space for Postgres, MinIO, and Ollama model volumes (~several GB for models) |
| OS            | Linux or macOS (Docker Desktop / Docker Engine)                                     |

> **Note:** Ollama models (`llama3.2`, `nomic-embed-text`) are downloaded after provisioning and may
> require a few GB of disk and bandwidth.

---

## Directory Structure

```text
villageos-cell/
├── apps/
│   ├── web/                 # User interface
│   │   ├── Dockerfile
│   │   ├── package.json
│   │   └── src/
│   ├── api/                 # Main backend and domain logic
│   │   ├── Dockerfile
│   │   ├── package.json
│   │   └── src/
│   └── worker/              # AI Steward async worker
│       ├── Dockerfile
│       ├── package.json
│       └── src/
│
├── infra/
│   ├── sql/
│   │   └── 001_init.sql     # Schema + migrations
│   └── terraform/
│       ├── local-docker/    # Terraform for the local Docker cell
│       │   ├── main.tf
│       │   ├── variables.tf
│       │   ├── outputs.tf
│       │   ├── providers.tf
│       │   ├── terraform.tfvars.example
│       │   └── versions.tf
│       └── k8s/             # Future Kubernetes mapping
│           ├── README.md
│           └── future/
│
├── data/
│   └── exports/             # JSON / CSV exports land here
│
├── scripts/
│   ├── pull-models.sh       # Pull Ollama models
│   ├── test-flow.sh         # End-to-end smoke test
│   └── db.sh                # psql helper
│
├── Makefile
├── .env.example
├── README.md
├── SPECIFICATION.md
├── PRD.md
├── ARCHITECTURE.md
└── CLAUDE.md
```

---

## Setup & Installation

### 1. Clone and configure

```bash
git clone <repo>
cd villageos-cell

# Copy the example Terraform variables (do NOT commit the real file)
cp infra/terraform/local-docker/terraform.tfvars.example \
   infra/terraform/local-docker/terraform.tfvars

# Optionally copy application env defaults
cp .env.example .env
```

> **Security:** Never commit `terraform.tfvars` or `.env`. Only the `*.example` files are tracked.

### 2. Provision the cell with Terraform (via Make)

```bash
make infra-init     # terraform init
make infra-up       # terraform apply -auto-approve  → starts all containers
make pull-models    # downloads llama3.2 + nomic-embed-text into the Ollama volume
make test-flow      # runs the Sprint 1 AC assertion suite (Claim→Export E2E lands in S5+)
```

Under the hood, `make infra-up` runs Terraform inside `infra/terraform/local-docker/`:

```bash
cd infra/terraform/local-docker
terraform init
terraform plan
terraform apply
# ...
terraform destroy   # to tear everything down (make infra-down)
```

Terraform provisions: the `villageos-network` Docker network, three persistent volumes
(`postgres_data`, `minio_data`, `ollama_models`), all images, and the seven containers with
deterministic names and restart policies.

### 3. Tear down

```bash
make infra-down     # terraform destroy -auto-approve → removes containers and network
```

**Data & volume behavior (ADR-0010):**

- **Restart preserves data.** Postgres, MinIO, and Ollama data lives in the named volumes
  `postgres_data` / `minio_data` / `ollama_models` and survives `docker restart` and container
  recreation (AC-T4). Redis is intentionally volume-less — its job queue is ephemeral.
- **`make infra-down` removes those volumes and their data by default** — a clean teardown. Back up
  anything you need first.
- To keep the data across a teardown, set `retain_volumes = true` in `terraform.tfvars`; the teardown
  then detaches the volumes from Terraform state before destroying, so Docker keeps them.
  (Re-provisioning over retained volumes requires `terraform import`, or remove them with
  `docker volume rm postgres_data minio_data ollama_models`.)

### 4. Verify persistence & teardown (AC-T4 / AC-T6)

These two assertion scripts are disruptive (they restart / destroy), so they are run by hand during
the M1 exit demo rather than by `make test-flow`:

```bash
# AC-T4 — write markers, restart Postgres/MinIO/Ollama, re-read (run with the Cell up):
bash infra/terraform/local-docker/tests/assert-restart-persistence.sh

# AC-T6 — after teardown, confirm containers/network are gone + volume behavior:
make infra-down && bash infra/terraform/local-docker/tests/assert-destroy.sh
```

(Ollama model persistence is exercised only after `make pull-models`.)

---

## Service URLs

After `make infra-up`, `terraform output` prints the four host-reachable URLs (web, api, MinIO
console, Ollama). Exposure follows ADR-0013 — only those four are published, bound to the host
loopback; Postgres, Redis, and the MinIO S3 API are reachable only from inside `villageos-network`:

| Service        | Address                | Exposure                          | Purpose                             |
| -------------- | ---------------------- | --------------------------------- | ----------------------------------- |
| Web            | http://localhost:3000  | host loopback (127.0.0.1)         | Dashboard, claims, metrics, export  |
| API            | http://localhost:8080  | host loopback (127.0.0.1)         | REST backend                        |
| MinIO Console  | http://127.0.0.1:9001  | host loopback (127.0.0.1)         | Object storage UI (proof artifacts) |
| Ollama         | http://127.0.0.1:11434 | host loopback (127.0.0.1)         | Local LLM inference                 |
| MinIO API (S3) | minio:9000             | internal-only (villageos-network) | S3-compatible endpoint              |
| Postgres       | postgres:5432          | internal-only (use `make db`)     | Canonical state store               |
| Redis          | redis:6379             | internal-only                     | AI job queue                        |

---

## Usage Walkthrough

### Health check

```bash
curl http://localhost:8080/health
curl http://localhost:8080/ready
```

### Create your first claim

```bash
curl -X POST http://localhost:8080/claims \
  -H "Content-Type: application/json" \
  -d '{
    "title": "The community needs better project coordination",
    "description": "Conversations stay fragmented and never become traceable decisions.",
    "type": "need"
  }'
```

Creating a claim records a `claim.created` event and enqueues an AI Steward job. The worker calls
Ollama, saves an `ai_insight`, and records an `ai_insight.created` event.

### Attach a proof

```bash
curl -X POST http://localhost:8080/claims/<claim_id>/proofs \
  -H "Content-Type: application/json" \
  -d '{
    "proof_type": "link",
    "uri": "https://example.org/meeting-notes",
    "description": "Notes showing the recurring coordination gap."
  }'
```

### Request AI analysis

```bash
curl -X POST http://localhost:8080/claims/<claim_id>/ai/analyze
curl http://localhost:8080/claims/<claim_id>/ai-insights
```

### View metrics

```bash
curl http://localhost:8080/metrics
curl http://localhost:8080/metrics/coordination
```

Or open the **Dashboard** at http://localhost:3000 to see claims, proofs, proof-to-claim ratio,
decisions, projects, AI insights, and the exploratory **CCI-v0** (Coordination Capacity Index).

### Export the dataset

```bash
curl http://localhost:8080/export/json -o data/exports/villageos.json
curl http://localhost:8080/export/csv  -o data/exports/villageos.csv
```

---

## Make Targets

| Target             | Action                                             |
| ------------------ | -------------------------------------------------- |
| `make infra-init`  | `terraform init`                                   |
| `make infra-plan`  | `terraform plan`                                   |
| `make infra-up`    | `terraform apply -auto-approve` (start the cell)   |
| `make infra-down`  | `terraform destroy -auto-approve` (stop the cell)  |
| `make pull-models` | Pull `llama3.2` and `nomic-embed-text` into Ollama |
| `make logs-api`    | Follow API container logs                          |
| `make logs-worker` | Follow worker container logs                       |
| `make logs-web`    | Follow web container logs                          |
| `make db`          | Open `psql` inside the Postgres container          |
| `make test-flow`   | Run the end-to-end smoke test                      |

---

## Next Steps: Kubernetes / k3s

VillageOS Cell is **cluster-ready by design**. The local Docker resources map cleanly onto
Kubernetes through a second Terraform module (`infra/terraform/k8s/`):

| Terraform Local Docker      | Terraform Kubernetes                                   |
| --------------------------- | ------------------------------------------------------ |
| `docker_container.web`      | `kubernetes_deployment.web` + `kubernetes_service.web` |
| `docker_container.api`      | `kubernetes_deployment.api` + `kubernetes_service.api` |
| `docker_container.worker`   | `kubernetes_deployment.worker`                         |
| `docker_container.postgres` | `kubernetes_stateful_set.postgres` or managed Postgres |
| `docker_container.redis`    | `kubernetes_deployment.redis` or managed Redis         |
| `docker_container.minio`    | `kubernetes_stateful_set.minio` or external S3         |
| `docker_container.ollama`   | `kubernetes_deployment.ollama` with PVC                |
| Docker volumes              | PersistentVolumeClaims                                 |
| Docker network              | Kubernetes Services                                    |
| Terraform variables         | ConfigMaps and Secrets                                 |

The progression is: **Terraform + Docker → Terraform + Kubernetes (k3s/kind/k3d) → Terraform + cloud**.
See [ARCHITECTURE.md](./ARCHITECTURE.md#scalability--performance) for details.

---

## Commit Conventions

This project follows the **[Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/)**
specification. Every commit message MUST be structured as:

```text
<type>[optional scope][!]: <description>

[optional body]

[optional footer(s)]
```

### Commit types

| Type       | When to use                                                    |
| ---------- | -------------------------------------------------------------- |
| `feat`     | A new feature (e.g. a new endpoint, screen, or metric)         |
| `fix`      | A bug fix                                                      |
| `docs`     | Documentation only (README, SPECIFICATION, ARCHITECTURE, PRD…) |
| `refactor` | Code change that neither fixes a bug nor adds a feature        |
| `perf`     | A performance improvement                                      |
| `test`     | Adding or correcting tests                                     |
| `build`    | Build system, Dockerfiles, dependencies                        |
| `ci`       | CI configuration and scripts                                   |
| `chore`    | Maintenance tasks that don't touch `src` or tests              |
| `revert`   | Reverts a previous commit                                      |

### Recommended scopes

`web`, `api`, `worker`, `infra`, `terraform`, `sql`, `scripts`, `docs`, `metrics`, `ai`.

### Examples

```text
feat(api): add POST /claims endpoint
feat(worker): call Ollama and persist ai_insight
fix(infra): set restart policy on villageos-postgres container
docs(architecture): document Docker→Kubernetes resource mapping
refactor(api): extract inference adapter behind a provider interface
build(terraform): pin kreuzwerker/docker provider to ~> 3.0
```

### Breaking changes

Indicate breaking changes with a `!` after the type/scope **and/or** a `BREAKING CHANGE:` footer:

```text
feat(api)!: change claim status enum values

BREAKING CHANGE: `validated` status renamed to `verified`.
```

Conventional Commits keep history machine-readable, enable automated changelogs, and map directly to
semantic versioning (`fix` → PATCH, `feat` → MINOR, `BREAKING CHANGE` → MAJOR).

---

## Additional Documentation

| Document                                          | Purpose                                                                       |
| ------------------------------------------------- | ----------------------------------------------------------------------------- |
| [SPECIFICATION.md](./SPECIFICATION.md)            | Detailed technical specification (requirements, data model, APIs, flows)      |
| [PRD.md](./PRD.md)                                | Product Requirements Document (purpose, features, use cases, success metrics) |
| [ARCHITECTURE.md](./ARCHITECTURE.md)              | Architecture overview, diagrams, design patterns, and decisions               |
| [CLAUDE.md](./CLAUDE_VILLAGEOS_CELL_TERRAFORM.md) | Original build brief / agent instructions                                     |

---

## Development Principles

```text
Local-first.  Cloud-optional.  Cluster-ready.  Terraform-managed.
Evidence-based.  Human-in-the-loop.  Metrics-driven.  Research-oriented.
```

Use **boring technology**. Keep the POC small. Prefer a working vertical slice over a broad,
unfinished system. The AI Steward **supports** coordination — it never replaces collective decision
making, and every AI output remains human-reviewable.
