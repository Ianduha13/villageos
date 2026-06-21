# CLAUDE.md — VillageOS Cell v0.1 Terraform Edition

## Mission

Build a minimal, local-first, cloud-optional, cluster-ready proof of concept for **VillageOS**, using **Terraform as the primary infrastructure orchestration layer**.

VillageOS is an experimental coordination infrastructure that tests the thesis:

> Claims + Proofs + AI Steward can make collective coordination visible, measurable, and actionable.

The goal is not to build a full product yet.  
The goal is to build a working POC that validates the core flow:

```text
Claim → Proof → AI Steward → Metrics → Dashboard → Export
```

This repository should run locally using Docker containers provisioned by Terraform, and be designed so the same architecture can later migrate to Kubernetes, k3s, kind, k3d, or another clustering technology.

---

## Core Thesis

As artificial intelligence becomes abundant, intelligence itself stops being the main bottleneck.

The next bottlenecks are:

- trust
- coordination
- collective decision making
- governance
- stewardship

VillageOS is a research platform for testing this transition:

```text
Intelligence
→ Trust
→ Coordination
→ Stewardship
→ More Life
```

The POC should demonstrate the smallest possible technical proof of this thesis.

---

## Infrastructure Principle

Use Terraform to define and provision infrastructure.

The progression should be:

```text
Terraform + Docker provider
→ local VillageOS Cell

Terraform + Kubernetes provider
→ k3s / kind / k3d VillageOS Cell

Terraform + cloud provider
→ optional future deployment
```

Do **not** use Docker Compose as the primary orchestration mechanism.

Docker Compose may be referenced only for comparison or migration notes.

---

## Architecture

Build a minimal **VillageOS Cell**:

```text
VillageOS Cell
│
├── Interface
│   └── web
│
├── Core
│   ├── api
│   ├── postgres + pgvector
│   └── event_log
│
├── Evidence
│   └── minio
│
├── Coordination Intelligence
│   ├── redis
│   ├── ai-steward-worker
│   └── ollama local inference
│
└── Metrics
    ├── dashboard
    └── export
```

---

## Required Services

Terraform must provision the following local Docker resources:

| Service             | Purpose                                                            |
| ------------------- | ------------------------------------------------------------------ |
| `web`               | User interface for creating claims, adding proofs, viewing metrics |
| `api`               | Main backend and domain logic                                      |
| `worker`            | AI Steward async worker                                            |
| `postgres`          | Canonical state store                                              |
| `pgvector`          | Semantic similarity / embeddings support                           |
| `redis`             | Queue for AI jobs                                                  |
| `minio`             | Local object storage for proof artifacts                           |
| `ollama`            | Local LLM inference service                                        |
| `villageos-network` | Dedicated Docker network                                           |
| `postgres_data`     | Persistent Postgres volume                                         |
| `minio_data`        | Persistent MinIO volume                                            |
| `ollama_models`     | Persistent Ollama model volume                                     |

---

## Required Stack

Prefer simple, boring technology.

Recommended stack:

- Terraform
- Terraform Docker Provider
- Docker Engine
- Node.js 20+
- Express or Fastify
- PostgreSQL 16 with pgvector
- Redis 7
- MinIO
- Ollama
- React / Next.js or minimal web app
- Plain SQL migrations
- JSON export
- CSV export

Avoid overengineering at this stage.

Do **not** introduce:

- Kafka
- blockchain
- IPFS
- service mesh
- Istio
- Vault
- ArgoCD
- multi-region deployment
- heavy observability stacks
- excessive microservices

Unless explicitly asked later.

Terraform is required, but keep it simple.

---

## Repository Structure

Create this structure:

```text
villageos-cell/
├── apps/
│   ├── web/
│   │   ├── Dockerfile
│   │   ├── package.json
│   │   └── src/
│   │
│   ├── api/
│   │   ├── Dockerfile
│   │   ├── package.json
│   │   └── src/
│   │
│   └── worker/
│       ├── Dockerfile
│       ├── package.json
│       └── src/
│
├── infra/
│   ├── sql/
│   │   └── 001_init.sql
│   │
│   └── terraform/
│       ├── local-docker/
│       │   ├── main.tf
│       │   ├── variables.tf
│       │   ├── outputs.tf
│       │   ├── providers.tf
│       │   ├── terraform.tfvars.example
│       │   └── versions.tf
│       │
│       └── k8s/
│           ├── README.md
│           └── future/
│
├── data/
│   └── exports/
│
├── scripts/
│   ├── pull-models.sh
│   ├── test-flow.sh
│   └── db.sh
│
├── Makefile
├── .env.example
├── README.md
└── CLAUDE.md
```

---

## Environment Variables

Create `.env.example` with application defaults:

```env
PROJECT_NAME=villageos

POSTGRES_DB=villageos
POSTGRES_USER=village
POSTGRES_PASSWORD=village

REDIS_URL=redis://redis:6379

MINIO_ROOT_USER=village
MINIO_ROOT_PASSWORD=villagepassword
S3_ENDPOINT=http://minio:9000
S3_BUCKET=proofs

LLM_PROVIDER=local
LLM_BASE_URL=http://ollama:11434
LLM_CHAT_MODEL=llama3.2
LLM_EMBEDDING_MODEL=nomic-embed-text

API_PORT=8080
WEB_PORT=3000
```

Create `infra/terraform/local-docker/terraform.tfvars.example` with Terraform values:

```hcl
project_name = "villageos"

postgres_db       = "villageos"
postgres_user     = "village"
postgres_password = "village"

minio_root_user     = "village"
minio_root_password = "villagepassword"
s3_bucket           = "proofs"

api_port    = 8080
web_port    = 3000
postgres_port = 5432
redis_port    = 6379
minio_api_port = 9000
minio_console_port = 9001
ollama_port = 11434

llm_chat_model      = "llama3.2"
llm_embedding_model = "nomic-embed-text"
```

Do not commit real secrets.

---

## Terraform Local Docker Requirements

Implement Terraform in:

```text
infra/terraform/local-docker/
```

Terraform must provision:

1. Docker network
2. Docker volumes
3. Docker images
4. Docker containers
5. Local ports
6. Environment variables
7. Basic restart policies
8. Outputs for service URLs

---

## Terraform Files

### `versions.tf`

Use version constraints.

```hcl
terraform {
  required_version = ">= 1.7.0"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}
```

### `providers.tf`

```hcl
provider "docker" {}
```

### `variables.tf`

Define variables for:

- project name
- ports
- database credentials
- minio credentials
- model names
- image names
- local paths

### `main.tf`

Provision:

- `docker_network.villageos`
- `docker_volume.postgres_data`
- `docker_volume.minio_data`
- `docker_volume.ollama_models`
- `docker_image.postgres`
- `docker_image.redis`
- `docker_image.minio`
- `docker_image.ollama`
- `docker_image.api`
- `docker_image.worker`
- `docker_image.web`
- `docker_container.postgres`
- `docker_container.redis`
- `docker_container.minio`
- `docker_container.ollama`
- `docker_container.api`
- `docker_container.worker`
- `docker_container.web`

### `outputs.tf`

Expose:

```hcl
output "web_url" {
  value = "http://localhost:${var.web_port}"
}

output "api_url" {
  value = "http://localhost:${var.api_port}"
}

output "minio_console_url" {
  value = "http://localhost:${var.minio_console_port}"
}

output "ollama_url" {
  value = "http://localhost:${var.ollama_port}"
}
```

---

## Terraform Container Naming

Use deterministic names:

```text
villageos-postgres
villageos-redis
villageos-minio
villageos-ollama
villageos-api
villageos-worker
villageos-web
```

Use one Docker network:

```text
villageos-network
```

Inside the Docker network, services must resolve by name:

```text
postgres
redis
minio
ollama
api
worker
web
```

If Terraform Docker provider requires explicit aliases, configure network aliases.

---

## Required Terraform Behavior

The following commands must work:

```bash
cd infra/terraform/local-docker
terraform init
terraform plan
terraform apply
terraform destroy
```

The repository root Makefile should wrap them:

```bash
make infra-init
make infra-plan
make infra-up
make infra-down
```

---

## Domain Model

Implement the following minimal entities.

### `persons`

Represents a participant.

Fields:

- `id`
- `name`
- `role`
- `created_at`

### `claims`

Represents a structured statement, need, problem, observation, opportunity, or proposal.

Fields:

- `id`
- `title`
- `description`
- `type`
- `status`
- `priority`
- `created_by`
- `created_at`

Valid claim types:

- `observation`
- `need`
- `opportunity`
- `proposal`
- `risk`
- `decision_request`

Valid statuses:

- `open`
- `needs_proof`
- `under_review`
- `verified`
- `decided`
- `archived`

### `proofs`

Represents evidence attached to claims.

Fields:

- `id`
- `claim_id`
- `proof_type`
- `uri`
- `description`
- `created_by`
- `created_at`

Valid proof types:

- `image`
- `document`
- `link`
- `observation`
- `measurement`
- `testimony`
- `sensor_data`
- `other`

### `decisions`

Represents collective decisions.

Fields:

- `id`
- `claim_id`
- `decision`
- `rationale`
- `created_at`

### `projects`

Represents microprojects created from claims or decisions.

Fields:

- `id`
- `title`
- `claim_id`
- `status`
- `created_at`

### `events`

This is the coordination ledger.

Fields:

- `id`
- `event_type`
- `actor_id`
- `entity_type`
- `entity_id`
- `payload`
- `created_at`

Every important action should generate an event.

Examples:

- `claim.created`
- `proof.attached`
- `decision.created`
- `project.created`
- `ai_insight.created`
- `status.changed`

### `ai_insights`

Represents outputs from the AI Steward.

Fields:

- `id`
- `entity_type`
- `entity_id`
- `insight_type`
- `content`
- `model_provider`
- `model_name`
- `prompt_version`
- `human_review_status`
- `created_at`

Valid insight types:

- `claim_summary`
- `missing_proofs`
- `duplicate_detection`
- `next_action_suggestion`
- `coordination_summary`
- `decision_support`

Valid human review statuses:

- `pending`
- `accepted`
- `rejected`
- `edited`

---

## Required API Endpoints

Implement minimal REST endpoints.

### Health

```http
GET /health
GET /ready
```

### Claims

```http
POST /claims
GET /claims
GET /claims/:id
PATCH /claims/:id
```

### Proofs

```http
POST /claims/:id/proofs
GET /claims/:id/proofs
```

### Decisions

```http
POST /claims/:id/decisions
GET /decisions
```

### Projects

```http
POST /projects
GET /projects
PATCH /projects/:id
```

### AI Insights

```http
GET /claims/:id/ai-insights
POST /claims/:id/ai/analyze
```

### Metrics

```http
GET /metrics
GET /metrics/coordination
GET /export/json
GET /export/csv
```

---

## AI Steward Behavior

The AI Steward must run asynchronously through Redis.

When a claim is created:

```text
api creates claim
→ api writes event
→ api pushes job to Redis
→ worker calls Ollama
→ worker saves ai_insight
→ worker writes event
```

The AI Steward should help with:

1. summarizing the claim
2. identifying missing proofs
3. suggesting the next action
4. detecting possible duplicate claims
5. preparing a decision-support summary

The AI Steward must **not** make final decisions.

All AI outputs must be human-reviewable.

---

## Local Inference

Use Ollama as the default local inference service.

Default models:

```text
chat model: llama3.2
embedding model: nomic-embed-text
```

After Terraform creates the Ollama container, pull models with:

```bash
scripts/pull-models.sh
```

That script should run:

```bash
docker exec villageos-ollama ollama pull llama3.2
docker exec villageos-ollama ollama pull nomic-embed-text
```

The app should use:

```env
LLM_PROVIDER=local
LLM_BASE_URL=http://ollama:11434
LLM_CHAT_MODEL=llama3.2
LLM_EMBEDDING_MODEL=nomic-embed-text
```

Design the inference adapter so that later we can support:

- Ollama
- llama.cpp server
- vLLM OpenAI-compatible server
- external OpenAI-compatible APIs

---

## Metrics Framework

The research target is the metric framework.

Implement these basic metrics:

```json
{
  "claim_count": 0,
  "valid_claim_count": 0,
  "proof_count": 0,
  "proof_to_claim_ratio": 0,
  "verified_claim_coverage": 0,
  "decision_count": 0,
  "project_count": 0,
  "collaboration_count": 0,
  "ai_insight_count": 0,
  "time_to_decision_avg_minutes": null,
  "coordination_capacity_index_v0": 0
}
```

### CCI-v0

Implement a simple exploratory Coordination Capacity Index:

```text
CCI-v0 =
average_normalized(
  claim_quality,
  proof_coverage,
  decision_speed,
  project_progress,
  ai_support_coverage
)
```

For the POC, use simple formulas.

Example:

```text
claim_quality = valid_claim_count / claim_count
proof_coverage = claims_with_proof / claim_count
decision_speed = inverse normalized average time to decision
project_progress = completed_projects / total_projects
ai_support_coverage = claims_with_ai_insight / claim_count
```

If data is missing, return `null` for that submetric and calculate CCI from available values.

---

## Web UI Requirements

Build a minimal web interface with these screens:

### Dashboard

Show:

- total claims
- total proofs
- proof-to-claim ratio
- decisions
- projects
- AI insights
- CCI-v0

### Claims

Allow:

- create claim
- list claims
- view claim detail
- update status
- attach proof
- request AI analysis

### Claim Detail

Show:

- claim title
- description
- status
- proofs
- decisions
- AI insights
- event history

### Metrics

Show:

- JSON metrics
- simple cards
- optional chart

### Export

Allow:

- export JSON
- export CSV

---

## Makefile Requirements

Create a root `Makefile` with:

```makefile
TF_DIR=infra/terraform/local-docker

infra-init:
	cd $(TF_DIR) && terraform init

infra-plan:
	cd $(TF_DIR) && terraform plan

infra-up:
	cd $(TF_DIR) && terraform apply -auto-approve

infra-down:
	cd $(TF_DIR) && terraform destroy -auto-approve

pull-models:
	./scripts/pull-models.sh

logs-api:
	docker logs -f villageos-api

logs-worker:
	docker logs -f villageos-worker

logs-web:
	docker logs -f villageos-web

db:
	docker exec -it villageos-postgres psql -U village -d villageos

test-flow:
	./scripts/test-flow.sh
```

---

## Scripts

### `scripts/pull-models.sh`

```bash
#!/usr/bin/env bash
set -euo pipefail

docker exec villageos-ollama ollama pull llama3.2
docker exec villageos-ollama ollama pull nomic-embed-text
```

### `scripts/test-flow.sh`

```bash
#!/usr/bin/env bash
set -euo pipefail

curl -X POST http://localhost:8080/claims \
  -H "Content-Type: application/json" \
  -d '{
    "title": "A comunidade precisa melhorar sua coordenação de projetos",
    "description": "As conversas ficam fragmentadas e não viram decisões rastreáveis.",
    "type": "need"
  }'

echo
curl http://localhost:8080/claims
echo
curl http://localhost:8080/metrics
echo
```

---

## Terraform Acceptance Criteria

Terraform is successful when:

```text
[ ] `terraform init` succeeds
[ ] `terraform plan` succeeds
[ ] `terraform apply` starts all containers
[ ] Docker network is created
[ ] Docker volumes are created
[ ] containers have deterministic names
[ ] Postgres persists data after container restart
[ ] MinIO persists data after container restart
[ ] Ollama persists model downloads after container restart
[ ] Terraform outputs web, api, minio and ollama URLs
[ ] `terraform destroy` removes containers and network
[ ] persistent volume behavior is documented
```

---

## Application Acceptance Criteria

The POC is successful when the following checklist passes:

```text
[ ] `/health` returns ok
[ ] user can create a claim
[ ] claim is persisted in Postgres
[ ] `claim.created` event is recorded
[ ] worker receives async job
[ ] worker calls local Ollama
[ ] AI insight is saved
[ ] `ai_insight.created` event is recorded
[ ] user can attach a proof to a claim
[ ] `proof.attached` event is recorded
[ ] metrics endpoint returns proof-to-claim ratio
[ ] dashboard displays metrics
[ ] JSON export works
[ ] CSV export works
[ ] services can restart without losing Postgres or MinIO data
```

---

## README Requirements

Create a `README.md` with:

1. project description
2. architecture diagram in text
3. prerequisites
4. Terraform setup instructions
5. commands
6. how to pull Ollama models
7. how to create first claim
8. how to view metrics
9. how to export data
10. next steps for Kubernetes/k3s

---

## Required Setup Flow

The README should instruct users to run:

```bash
git clone <repo>
cd villageos-cell

cp infra/terraform/local-docker/terraform.tfvars.example infra/terraform/local-docker/terraform.tfvars

make infra-init
make infra-up
make pull-models
make test-flow
```

Then open:

```text
web: http://localhost:3000
api: http://localhost:8080
minio: http://localhost:9001
ollama: http://localhost:11434
```

---

## Kubernetes Readiness

Do not implement full Kubernetes yet unless asked.

But design with this mapping in mind:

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

Future Kubernetes Terraform structure:

```text
infra/terraform/k8s/
├── providers.tf
├── versions.tf
├── variables.tf
├── namespace.tf
├── configmaps.tf
├── secrets.tf
├── postgres.tf
├── redis.tf
├── minio.tf
├── ollama.tf
├── api.tf
├── worker.tf
├── web.tf
├── ingress.tf
└── outputs.tf
```

---

## Security and Governance Requirements

For this POC:

- do not collect unnecessary personal data
- do not expose Ollama publicly outside local development
- do not expose MinIO without credentials
- do not commit `terraform.tfvars`
- do not commit `.env`
- commit only `.env.example` and `terraform.tfvars.example`
- every AI insight must include model provider and model name
- every AI suggestion must remain reviewable by humans
- AI must support coordination, not replace collective decision making

Add `.gitignore` entries:

```gitignore
.env
*.tfvars
.terraform/
.terraform.lock.hcl
terraform.tfstate
terraform.tfstate.*
node_modules/
data/exports/*.csv
data/exports/*.json
```

Note: `.terraform.lock.hcl` is often committed in production Terraform workflows. For this POC, it may be ignored initially unless the team wants reproducible provider locking.

---

## Development Principles

Follow these principles:

```text
Local-first.
Cloud-optional.
Cluster-ready.
Terraform-managed.
Evidence-based.
Human-in-the-loop.
Metrics-driven.
Research-oriented.
```

Use boring technology.

Keep the POC small.

Prefer a working vertical slice over a broad unfinished system.

---

## Final Deliverable

The final result should be a runnable monorepo where a user can:

1. clone the repo
2. copy `terraform.tfvars.example` to `terraform.tfvars`
3. run `make infra-init`
4. run `make infra-up`
5. run `make pull-models`
6. open the web UI
7. create claims
8. attach proofs
9. receive AI Steward insights
10. see metrics
11. export the dataset
12. run `make infra-down`

The final demo should prove:

> VillageOS can transform fragmented conversation into verifiable coordination objects and measurable coordination signals.

And technically:

> Terraform can provision a complete local VillageOS Cell that is ready to evolve toward Kubernetes/k3s clustering.
