# VillageOS Cell — Technical Specification

**Document type:** Technical Specification
**Project:** VillageOS Cell v0.1 (Terraform Edition)
**Status:** Proof of Concept (POC)
**Related documents:** [README.md](./README.md) · [PRD.md](./PRD.md) · [ARCHITECTURE.md](./ARCHITECTURE.md)

---

## 1. Overview & Objectives

### 1.1 Overview

VillageOS Cell is a minimal, local-first, cloud-optional, cluster-ready proof of concept for
**VillageOS**, an experimental coordination infrastructure. The system tests a single thesis:

> Claims + Proofs + AI Steward can make collective coordination visible, measurable, and actionable.

A "Cell" is the smallest self-contained deployable unit of VillageOS. This specification defines a
single local Cell, provisioned with **Terraform as the primary orchestration layer**, running on
Docker, and explicitly designed to migrate to Kubernetes (k3s/kind/k3d) or the cloud without
re-architecture.

### 1.2 Objectives

- **O1** — Validate the end-to-end flow: `Claim → Proof → AI Steward → Metrics → Dashboard → Export`.
- **O2** — Use Terraform (not Docker Compose) to provision a complete local Cell reproducibly.
- **O3** — Provide an asynchronous, human-in-the-loop **AI Steward** backed by local inference (Ollama).
- **O4** — Produce a research-grade **metrics framework**, including the exploratory Coordination
  Capacity Index (**CCI-v0**).
- **O5** — Keep the implementation a small, working vertical slice using boring technology.
- **O6** — Preserve a clean Docker → Kubernetes mapping for future clustering.

### 1.3 Non-Objectives (for this POC)

A full product, multi-region deployment, heavy observability, microservice proliferation, and the
technologies explicitly excluded in §5.3 are out of scope.

---

## 2. Functional Requirements

Functional requirements are identified as **FR-#**.

### 2.1 Claims

| ID   | Requirement                                                                                                  |
| ---- | ------------------------------------------------------------------------------------------------------------ |
| FR-1 | The system SHALL allow a user to create a claim (`POST /claims`).                                            |
| FR-2 | The system SHALL list claims (`GET /claims`) and return a single claim (`GET /claims/:id`).                  |
| FR-3 | The system SHALL allow updating a claim, including its status (`PATCH /claims/:id`).                         |
| FR-4 | A claim SHALL have a `type` from the valid claim-type enum and a `status` from the valid status enum (§4.2). |
| FR-5 | Creating a claim SHALL record a `claim.created` event in the event ledger.                                   |

### 2.2 Proofs

| ID    | Requirement                                                                          |
| ----- | ------------------------------------------------------------------------------------ |
| FR-6  | The system SHALL allow attaching a proof to a claim (`POST /claims/:id/proofs`).     |
| FR-7  | The system SHALL list a claim's proofs (`GET /claims/:id/proofs`).                   |
| FR-8  | A proof SHALL have a `proof_type` from the valid proof-type enum (§4.3).             |
| FR-9  | Attaching a proof SHALL record a `proof.attached` event.                             |
| FR-10 | Proof artifacts (files) SHALL be storable in MinIO; proofs reference them via `uri`. |

### 2.3 Decisions

| ID    | Requirement                                                                             |
| ----- | --------------------------------------------------------------------------------------- |
| FR-11 | The system SHALL allow recording a decision for a claim (`POST /claims/:id/decisions`). |
| FR-12 | The system SHALL list decisions (`GET /decisions`).                                     |
| FR-13 | Creating a decision SHALL record a `decision.created` event.                            |

### 2.4 Projects

| ID    | Requirement                                                                             |
| ----- | --------------------------------------------------------------------------------------- |
| FR-14 | The system SHALL allow creating microprojects from claims/decisions (`POST /projects`). |
| FR-15 | The system SHALL list (`GET /projects`) and update (`PATCH /projects/:id`) projects.    |
| FR-16 | Creating a project SHALL record a `project.created` event.                              |

### 2.5 AI Steward Insights

| ID    | Requirement                                                                         |
| ----- | ----------------------------------------------------------------------------------- |
| FR-17 | The system SHALL run AI analysis asynchronously through Redis (§6.2).               |
| FR-18 | A user SHALL be able to request analysis (`POST /claims/:id/ai/analyze`).           |
| FR-19 | The system SHALL list AI insights for a claim (`GET /claims/:id/ai-insights`).      |
| FR-20 | Every AI insight SHALL record `model_provider`, `model_name`, and `prompt_version`. |
| FR-21 | Every AI insight SHALL carry a `human_review_status` and remain human-reviewable.   |
| FR-22 | The AI Steward SHALL NOT make final decisions.                                      |
| FR-23 | Producing an insight SHALL record an `ai_insight.created` event.                    |

### 2.6 Metrics & Export

| ID    | Requirement                                                                                              |
| ----- | -------------------------------------------------------------------------------------------------------- |
| FR-24 | The system SHALL expose aggregate metrics (`GET /metrics`) including the 11-field metrics object (§7.1). |
| FR-25 | The system SHALL expose coordination-specific metrics (`GET /metrics/coordination`).                     |
| FR-26 | The system SHALL compute **CCI-v0** from available submetrics, returning `null` for missing ones (§7.2). |
| FR-27 | The system SHALL export the dataset as JSON (`GET /export/json`) and CSV (`GET /export/csv`).            |

### 2.7 Health & Readiness

| ID    | Requirement                                                                    |
| ----- | ------------------------------------------------------------------------------ |
| FR-28 | The system SHALL expose `GET /health` (liveness) and `GET /ready` (readiness). |

### 2.8 Web Interface

| ID    | Requirement                                                                                                       |
| ----- | ----------------------------------------------------------------------------------------------------------------- |
| FR-29 | The web UI SHALL provide a Dashboard (totals, ratios, decisions, projects, AI insights, CCI-v0).                  |
| FR-30 | The web UI SHALL allow create/list/view of claims, status update, proof attach, and AI analysis request.          |
| FR-31 | The Claim Detail screen SHALL show title, description, status, proofs, decisions, AI insights, and event history. |
| FR-32 | The web UI SHALL provide a Metrics screen and JSON/CSV export actions.                                            |

---

## 3. Non-Functional Requirements

Non-functional requirements are identified as **NFR-#**.

| ID     | Category                 | Requirement                                                                                                                                              |
| ------ | ------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------- |
| NFR-1  | Orchestration            | Terraform SHALL be the primary provisioning mechanism. Docker Compose SHALL NOT be used for primary orchestration (only for comparison/migration notes). |
| NFR-2  | Reproducibility          | `terraform init/plan/apply/destroy` SHALL succeed from `infra/terraform/local-docker/`.                                                                  |
| NFR-3  | Persistence              | Postgres, MinIO, and Ollama data SHALL persist across container restarts via named Docker volumes.                                                       |
| NFR-4  | Local-first              | The full system SHALL run locally with no mandatory cloud dependency.                                                                                    |
| NFR-5  | Cluster-ready            | Resources SHALL map cleanly to Kubernetes (§8 of ARCHITECTURE).                                                                                          |
| NFR-6  | Determinism              | Containers SHALL use deterministic names (`villageos-*`) and a single network (`villageos-network`).                                                     |
| NFR-7  | Service discovery        | Services SHALL resolve each other by name on the Docker network (network aliases if required).                                                           |
| NFR-8  | Configuration            | Configuration SHALL be supplied via environment variables / Terraform variables (12-factor); no secrets committed.                                       |
| NFR-9  | Portability of inference | The inference adapter SHALL abstract the LLM provider to allow Ollama, llama.cpp, vLLM, or OpenAI-compatible backends.                                   |
| NFR-10 | Simplicity               | The system SHALL prefer boring technology and avoid the excluded stack (§5.3).                                                                           |
| NFR-11 | Security/Governance      | The system SHALL follow the security & governance rules in §9.                                                                                           |
| NFR-12 | Observability (minimal)  | Container logs SHALL be accessible (`make logs-*`); no heavy observability stack required.                                                               |

---

## 4. Data Model

The canonical store is **PostgreSQL 16 with pgvector**. The schema is created by
`infra/sql/001_init.sql`.

### 4.1 `persons`

| Field        | Notes            |
| ------------ | ---------------- |
| `id`         | Primary key      |
| `name`       | Display name     |
| `role`       | Participant role |
| `created_at` | Timestamp        |

### 4.2 `claims`

| Field         | Notes              |
| ------------- | ------------------ |
| `id`          | Primary key        |
| `title`       | Short title        |
| `description` | Free text          |
| `type`        | Enum (below)       |
| `status`      | Enum (below)       |
| `priority`    | Priority indicator |
| `created_by`  | FK → `persons.id`  |
| `created_at`  | Timestamp          |

**Valid claim types:** `observation`, `need`, `opportunity`, `proposal`, `risk`, `decision_request`.
**Valid statuses:** `open`, `needs_proof`, `under_review`, `verified`, `decided`, `archived`.

### 4.3 `proofs`

| Field         | Notes                                                       |
| ------------- | ----------------------------------------------------------- |
| `id`          | Primary key                                                 |
| `claim_id`    | FK → `claims.id`                                            |
| `proof_type`  | Enum (below)                                                |
| `uri`         | Pointer to artifact (e.g. MinIO/S3 object or external link) |
| `description` | Free text                                                   |
| `created_by`  | FK → `persons.id`                                           |
| `created_at`  | Timestamp                                                   |

**Valid proof types:** `image`, `document`, `link`, `observation`, `measurement`, `testimony`,
`sensor_data`, `other`.

### 4.4 `decisions`

| Field        | Notes              |
| ------------ | ------------------ |
| `id`         | Primary key        |
| `claim_id`   | FK → `claims.id`   |
| `decision`   | The decision taken |
| `rationale`  | Justification      |
| `created_at` | Timestamp          |

### 4.5 `projects`

| Field        | Notes            |
| ------------ | ---------------- |
| `id`         | Primary key      |
| `title`      | Project title    |
| `claim_id`   | FK → `claims.id` |
| `status`     | Project status   |
| `created_at` | Timestamp        |

### 4.6 `events` (coordination ledger)

Every important action generates an event — this table is the append-only coordination ledger.

| Field         | Notes                                                                                                                 |
| ------------- | --------------------------------------------------------------------------------------------------------------------- |
| `id`          | Primary key                                                                                                           |
| `event_type`  | e.g. `claim.created`, `proof.attached`, `decision.created`, `project.created`, `ai_insight.created`, `status.changed` |
| `actor_id`    | Who/what triggered it                                                                                                 |
| `entity_type` | Affected entity type                                                                                                  |
| `entity_id`   | Affected entity id                                                                                                    |
| `payload`     | JSON detail                                                                                                           |
| `created_at`  | Timestamp                                                                                                             |

### 4.7 `ai_insights`

| Field                 | Notes                             |
| --------------------- | --------------------------------- |
| `id`                  | Primary key                       |
| `entity_type`         | Target entity type (e.g. `claim`) |
| `entity_id`           | Target entity id                  |
| `insight_type`        | Enum (below)                      |
| `content`             | Insight text                      |
| `model_provider`      | e.g. `local` / `ollama`           |
| `model_name`          | e.g. `llama3.2`                   |
| `prompt_version`      | Prompt template version           |
| `human_review_status` | Enum (below)                      |
| `created_at`          | Timestamp                         |

**Valid insight types:** `claim_summary`, `missing_proofs`, `duplicate_detection`,
`next_action_suggestion`, `coordination_summary`, `decision_support`.
**Valid human review statuses:** `pending`, `accepted`, `rejected`, `edited`.

---

## 5. Technical Architecture

### 5.1 Services (Terraform-provisioned Docker resources)

| Service    | Container name       | Purpose                                          |
| ---------- | -------------------- | ------------------------------------------------ |
| `web`      | `villageos-web`      | User interface (claims, proofs, metrics, export) |
| `api`      | `villageos-api`      | Main backend and domain logic                    |
| `worker`   | `villageos-worker`   | AI Steward async worker                          |
| `postgres` | `villageos-postgres` | Canonical state store (+ pgvector)               |
| `redis`    | `villageos-redis`    | Queue for AI jobs                                |
| `minio`    | `villageos-minio`    | Object storage for proof artifacts               |
| `ollama`   | `villageos-ollama`   | Local LLM inference                              |

**Network:** `villageos-network` (single Docker network; services resolve by name).
**Volumes:** `postgres_data`, `minio_data`, `ollama_models` (persistent).

### 5.2 Ports

| Service       | Host port |
| ------------- | --------- |
| web           | 3000      |
| api           | 8080      |
| postgres      | 5432      |
| redis         | 6379      |
| minio API     | 9000      |
| minio console | 9001      |
| ollama        | 11434     |

### 5.3 Required Stack (and exclusions)

**Stack:** Terraform · Terraform Docker Provider (`kreuzwerker/docker ~> 3.0`) · Docker Engine ·
Node.js 20+ (Express or Fastify) · PostgreSQL 16 + pgvector · Redis 7 · MinIO · Ollama · Next.js Shadcn UI / tailwind
or minimal web app · plain SQL migrations · JSON & CSV export.

**Explicitly excluded** (unless requested later): Kafka, blockchain, IPFS, service mesh, Istio, Vault,
ArgoCD, multi-region deployment, heavy observability stacks, excessive microservices.

---

## 6. Main Components & Data Flows

### 6.1 Components

- **web** — presentation layer; talks only to the API over HTTP.
- **api** — domain logic, persistence, event writing, and Redis job enqueue.
- **worker** — consumes Redis jobs, calls Ollama, persists `ai_insights`, writes events.
- **postgres (+pgvector)** — canonical state and embeddings.
- **redis** — durable-enough job queue between api and worker.
- **minio** — S3-compatible object storage for proof artifacts.
- **ollama** — local inference for chat (`llama3.2`) and embeddings (`nomic-embed-text`).

### 6.2 AI Steward Async Flow

```text
api creates claim
  → api writes event (claim.created)
  → api pushes job to Redis
  → worker consumes job
  → worker calls Ollama
  → worker saves ai_insight
  → worker writes event (ai_insight.created)
```

The AI Steward helps to: (1) summarize the claim, (2) identify missing proofs, (3) suggest the next
action, (4) detect possible duplicate claims, and (5) prepare a decision-support summary. It MUST NOT
make final decisions, and all outputs are human-reviewable (FR-21, FR-22).

### 6.3 Claim Lifecycle (status flow)

```text
open → needs_proof → under_review → verified → decided → archived
```

Each transition records a `status.changed` event.

### 6.4 Export Flow

`GET /export/json` and `GET /export/csv` serialize the dataset (claims, proofs, decisions, projects,
events, ai_insights, metrics) into files under `data/exports/`.

---

## 7. Metrics Framework

### 7.1 Metrics object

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

### 7.2 CCI-v0 (Coordination Capacity Index)

An exploratory composite index:

```text
CCI-v0 = average_normalized(
  claim_quality,
  proof_coverage,
  decision_speed,
  project_progress,
  ai_support_coverage
)
```

POC submetric formulas:

```text
claim_quality       = valid_claim_count / claim_count
proof_coverage      = claims_with_proof / claim_count
decision_speed      = inverse normalized average time to decision
project_progress    = completed_projects / total_projects
ai_support_coverage = claims_with_ai_insight / claim_count
```

If data is missing, the affected submetric returns `null` and CCI-v0 is computed from the available
values (FR-26).

---

## 8. API Endpoint Catalog

| Group     | Method & Path                 | Purpose               |
| --------- | ----------------------------- | --------------------- |
| Health    | `GET /health`                 | Liveness              |
| Health    | `GET /ready`                  | Readiness             |
| Claims    | `POST /claims`                | Create claim          |
| Claims    | `GET /claims`                 | List claims           |
| Claims    | `GET /claims/:id`             | Get claim             |
| Claims    | `PATCH /claims/:id`           | Update claim / status |
| Proofs    | `POST /claims/:id/proofs`     | Attach proof          |
| Proofs    | `GET /claims/:id/proofs`      | List claim proofs     |
| Decisions | `POST /claims/:id/decisions`  | Record decision       |
| Decisions | `GET /decisions`              | List decisions        |
| Projects  | `POST /projects`              | Create project        |
| Projects  | `GET /projects`               | List projects         |
| Projects  | `PATCH /projects/:id`         | Update project        |
| AI        | `GET /claims/:id/ai-insights` | List AI insights      |
| AI        | `POST /claims/:id/ai/analyze` | Request AI analysis   |
| Metrics   | `GET /metrics`                | Aggregate metrics     |
| Metrics   | `GET /metrics/coordination`   | Coordination metrics  |
| Export    | `GET /export/json`            | Export JSON           |
| Export    | `GET /export/csv`             | Export CSV            |

---

## 9. Dependencies & Integrations

### 9.1 Terraform

- **Required version:** `>= 1.7.0`.
- **Provider:** `kreuzwerker/docker ~> 3.0`.
- Terraform provisions: Docker network, volumes, images, containers, ports, environment variables,
  restart policies, and outputs for service URLs (`web_url`, `api_url`, `minio_console_url`,
  `ollama_url`).

### 9.2 Local inference (Ollama)

- Default models: chat `llama3.2`, embeddings `nomic-embed-text`.
- Pulled post-provisioning via `scripts/pull-models.sh` (`make pull-models`).
- Application config:

```env
LLM_PROVIDER=local
LLM_BASE_URL=http://ollama:11434
LLM_CHAT_MODEL=llama3.2
LLM_EMBEDDING_MODEL=nomic-embed-text
```

- The inference adapter MUST be designed to later support: Ollama, llama.cpp server, vLLM
  OpenAI-compatible server, and external OpenAI-compatible APIs (NFR-9).

### 9.3 Object storage (MinIO / S3)

```env
MINIO_ROOT_USER=village
MINIO_ROOT_PASSWORD=villagepassword
S3_ENDPOINT=http://minio:9000
S3_BUCKET=proofs
```

### 9.4 Environment variables (application defaults)

```env
PROJECT_NAME=villageos
POSTGRES_DB=villageos
POSTGRES_USER=village
POSTGRES_PASSWORD=village
REDIS_URL=redis://redis:6379
API_PORT=8080
WEB_PORT=3000
```

> Secrets live only in `.env` / `terraform.tfvars`, which are **never** committed. Only the
> corresponding `*.example` files are tracked.

---

## 10. Acceptance Criteria

### 10.1 Terraform acceptance

```text
[ ] terraform init succeeds
[ ] terraform plan succeeds
[ ] terraform apply starts all containers
[ ] Docker network is created
[ ] Docker volumes are created
[ ] containers have deterministic names
[ ] Postgres persists data after container restart
[ ] MinIO persists data after container restart
[ ] Ollama persists model downloads after container restart
[ ] Terraform outputs web, api, minio and ollama URLs
[ ] terraform destroy removes containers and network
[ ] persistent volume behavior is documented
```

### 10.2 Application acceptance

```text
[ ] /health returns ok
[ ] user can create a claim
[ ] claim is persisted in Postgres
[ ] claim.created event is recorded
[ ] worker receives async job
[ ] worker calls local Ollama
[ ] AI insight is saved
[ ] ai_insight.created event is recorded
[ ] user can attach a proof to a claim
[ ] proof.attached event is recorded
[ ] metrics endpoint returns proof-to-claim ratio
[ ] dashboard displays metrics
[ ] JSON export works
[ ] CSV export works
[ ] services restart without losing Postgres or MinIO data
```

---

## 11. Contribution & Change Management

All commits and contributions to this specification and the codebase follow the
**[Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/)** convention. Changes
to this document SHOULD use the `docs` type (e.g. `docs(spec): clarify CCI-v0 submetric formulas`).
See the [Commit Conventions](./README.md#commit-conventions) section of the README for the full type
list, scopes, and examples.
