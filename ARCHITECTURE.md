# VillageOS Cell — Architecture

**Document type:** Architecture Document
**Project:** VillageOS Cell v0.1 (Terraform Edition)
**Related documents:** [README.md](./README.md) · [SPECIFICATION.md](./SPECIFICATION.md) · [PRD.md](./PRD.md)

---

## 1. Architecture Overview

VillageOS Cell is a small, **local-first** monorepo deployed as a set of Docker containers that are
provisioned and wired together by **Terraform** (the `kreuzwerker/docker` provider). It is composed
of three application services (`web`, `api`, `worker`) and four infrastructure services
(`postgres`, `redis`, `minio`, `ollama`), connected by a single Docker network and backed by three
persistent volumes.

The architecture is deliberately a **single vertical slice** that proves the flow:

```text
Claim → Proof → AI Steward → Metrics → Dashboard → Export
```

Three properties drive every decision:

- **Local-first / cloud-optional** — runs entirely on a laptop, no mandatory cloud service.
- **Cluster-ready** — every Docker resource has a clean Kubernetes counterpart (§8).
- **Terraform-managed** — infrastructure is declarative, reproducible, and version-controlled (IaC).

---

## 2. Components & Responsibilities

| Component                | Container            | Responsibility                                                                    | Talks to                |
| ------------------------ | -------------------- | --------------------------------------------------------------------------------- | ----------------------- |
| **Web**                  | `villageos-web`      | Presentation layer: Dashboard, Claims, Claim Detail, Metrics, Export              | api (HTTP)              |
| **API**                  | `villageos-api`      | Domain logic; persistence; writes events; enqueues AI jobs; serves metrics/export | postgres, redis, minio  |
| **Worker**               | `villageos-worker`   | AI Steward: consumes jobs, calls inference, persists `ai_insights`, writes events | redis, ollama, postgres |
| **Postgres (+pgvector)** | `villageos-postgres` | Canonical state store and embeddings                                              | —                       |
| **Redis**                | `villageos-redis`    | Async job queue between api and worker                                            | —                       |
| **MinIO**                | `villageos-minio`    | S3-compatible object storage for proof artifacts                                  | —                       |
| **Ollama**               | `villageos-ollama`   | Local LLM inference (chat + embeddings)                                           | —                       |

**Network:** `villageos-network` — a single Docker bridge network; services resolve each other by
name (`postgres`, `redis`, `minio`, `ollama`, `api`, `worker`, `web`), with network aliases if the
provider requires them.

**Volumes:** `postgres_data`, `minio_data`, `ollama_models` — persistent across container restarts.

---

## 3. Diagrams

### 3.1 Deployment topology

```text
                              ┌───────────────────────────────────────────────┐
                              │          villageos-network (Docker)            │
                              │                                                │
   Browser ── :3000 ───────▶  │  ┌────────┐        ┌────────┐                  │
                              │  │  web   │ ─HTTP─▶ │  api   │ ───────────────┐ │
                              │  └────────┘  :8080  └───┬────┘                │ │
   curl / API client ─:8080─▶ │                        │   │                 │ │
                              │            enqueue job  │   │ SQL             │ │
                              │                    ┌────▼─┐ │           ┌─────▼─┐
                              │                    │redis │ │           │postgres│  (+pgvector)
                              │                    └──┬───┘ │           └───┬───┘
                              │                       │     │ put/get       │  volume: postgres_data
                              │                  consume    ▼               │
                              │                    ┌──▼─────┐  ┌────────┐    │
                              │                    │ worker │─▶│ ollama │    │
                              │                    └───┬────┘  └────────┘    │
                              │                        │   :11434            │
                              │                        │   volume:           │
                              │                        │   ollama_models     │
                              │                        ▼                     │
                              │                    ┌────────┐  write ai_insight + events
                              │                    │ minio  │  (back to postgres)
                              │                    └────────┘
                              │              :9000 / :9001 · volume: minio_data
                              └───────────────────────────────────────────────┘
```

### 3.2 Claim → AI Steward sequence

```text
User        web         api            postgres        redis        worker        ollama
 │  create   │  POST     │                │              │            │             │
 │──────────▶│──────────▶│  INSERT claim  │              │            │             │
 │           │           │───────────────▶│              │            │             │
 │           │           │  INSERT event (claim.created) │            │             │
 │           │           │───────────────▶│              │            │             │
 │           │           │  enqueue job   │              │            │             │
 │           │           │──────────────────────────────▶│            │             │
 │   201     │           │                │              │            │             │
 │◀──────────┤◀──────────┤                │              │            │             │
 │           │           │                │   consume    │            │             │
 │           │           │                │              │───────────▶│             │
 │           │           │                │              │            │  infer      │
 │           │           │                │              │            │────────────▶│
 │           │           │                │              │            │◀────────────│
 │           │           │  INSERT ai_insight + event (ai_insight.created)         │
 │           │           │                │◀──────────────────────────│             │
```

The AI Steward path is **asynchronous**: the user's request returns immediately after the claim is
persisted and the job is enqueued. Insights appear once the worker completes — and are always
**human-reviewable** before they influence a decision.

### 3.3 Logical layering

```text
VillageOS Cell
├── Interface             → web
├── Core                  → api · postgres+pgvector · event_log (events)
├── Evidence              → minio
├── Coordination Intel.   → redis · ai-steward-worker · ollama
└── Metrics               → dashboard · export
```

---

## 4. Design Patterns

| Pattern                                         | Where                              | Why                                                                                                                                 |
| ----------------------------------------------- | ---------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| **Infrastructure as Code (IaC)**                | `infra/terraform/local-docker/`    | Declarative, reproducible provisioning; clean path to k8s/cloud.                                                                    |
| **Event ledger / event sourcing (lightweight)** | `events` table                     | Every important action emits an event, giving an auditable coordination history independent of mutable state.                       |
| **Asynchronous worker + queue**                 | `api` → `redis` → `worker`         | Decouples slow LLM inference from the request path; keeps the API responsive and lets workers scale independently.                  |
| **Provider / Adapter**                          | inference adapter                  | Abstracts the LLM backend so Ollama can be swapped for llama.cpp, vLLM, or any OpenAI-compatible API without touching domain logic. |
| **Human-in-the-loop review gate**               | `ai_insights.human_review_status`  | The AI Steward assists but never decides; insights carry `pending/accepted/rejected/edited`.                                        |
| **Twelve-factor configuration**                 | `.env` / `terraform.tfvars`        | Config via environment; no secrets in source; only `*.example` committed.                                                           |
| **Object storage offload**                      | `minio`                            | Binary proof artifacts live in S3-compatible storage, not the relational DB.                                                        |
| **Deterministic naming & single network**       | `villageos-*`, `villageos-network` | Predictable service discovery and idempotent infrastructure.                                                                        |

---

## 5. Architectural Decisions (ADR-style)

### ADR-1 — Terraform as primary orchestrator (not Docker Compose)

- **Context:** The Cell must run locally now but evolve to Kubernetes/cloud later.
- **Decision:** Use Terraform with the `kreuzwerker/docker` provider as the single orchestration
  layer. Docker Compose is referenced only for comparison/migration notes.
- **Rationale:** One declarative model spans local Docker → k8s → cloud; resources, variables, and
  outputs carry over. Compose would create a second, throwaway orchestration model.
- **Consequences:** Slightly more verbose locally; a large payoff in portability and reproducibility.

### ADR-2 — Local inference via Ollama, behind an adapter

- **Context:** The POC must be local-first and cost-free, yet not lock into one model server.
- **Decision:** Default to Ollama (`llama3.2`, `nomic-embed-text`); isolate it behind an inference
  adapter interface.
- **Rationale:** Local-first and private by default; the adapter keeps llama.cpp / vLLM / hosted
  OpenAI-compatible APIs as drop-in future options.
- **Consequences:** Model downloads require disk/bandwidth; inference latency depends on local hardware.

### ADR-3 — PostgreSQL 16 + pgvector as the single canonical store

- **Context:** The POC needs relational state and semantic similarity (duplicate detection).
- **Decision:** Use one Postgres instance with the pgvector extension for both relational data and
  embeddings.
- **Rationale:** "Boring technology"; avoids a separate vector database; one backup/restore surface.
- **Consequences:** Vector workloads share the primary DB — acceptable at POC scale, revisited at cluster scale.

### ADR-4 — Redis as the AI job queue

- **Context:** LLM calls are slow and must not block the API.
- **Decision:** Use Redis 7 as the queue between `api` and `worker`.
- **Rationale:** Simple, ubiquitous, low-overhead; sufficient for POC throughput.
- **Consequences:** Redis is in-memory; durability guarantees are modest — acceptable for the POC, and replaceable by a managed queue later.

### ADR-5 — MinIO for proof artifacts

- **Context:** Proofs can be files (images, documents) that don't belong in a relational table.
- **Decision:** Store artifacts in MinIO (S3-compatible); proofs reference them by `uri`.
- **Rationale:** S3-compatible API means the same code works against managed S3 in the cloud.
- **Consequences:** One more service to run locally; trivially swappable for external S3 later.

### ADR-6 — Exclude heavyweight infrastructure at POC stage

- **Context:** Risk of overengineering a research POC.
- **Decision:** Explicitly exclude Kafka, blockchain, IPFS, service mesh, Istio, Vault, ArgoCD,
  multi-region, heavy observability, and excessive microservices.
- **Rationale:** Keep the vertical slice small and shippable; add complexity only when justified.
- **Consequences:** Some production concerns are deferred by design.

---

## 6. Data & Control Flow Summary

1. **Write path:** `web`/client → `api` → `postgres` (state) + `events` (ledger) → `redis` (job).
2. **AI path:** `worker` ← `redis` → `ollama` (infer) → `postgres` (`ai_insights` + `events`).
3. **Evidence path:** `api` → `minio` (artifact), proof row references it by `uri`.
4. **Read path:** `web`/client → `api` → `postgres` (claims, metrics, CCI-v0).
5. **Export path:** `api` serializes the dataset → `data/exports/*.json|csv`.

Every important mutation appends to the `events` ledger (`claim.created`, `proof.attached`,
`decision.created`, `project.created`, `ai_insight.created`, `status.changed`), making coordination
history the source of truth for metrics.

---

## 7. Security & Governance

- Do not collect unnecessary personal data.
- Do not expose Ollama publicly outside local development.
- Do not expose MinIO without credentials.
- Never commit `terraform.tfvars` or `.env`; commit only the `*.example` files.
- Every AI insight records `model_provider` and `model_name`; every suggestion stays human-reviewable.
- AI **supports** coordination — it does not replace collective decision making.

`.gitignore` essentials:

```gitignore
.env
*.tfvars
.terraform/
# .terraform.lock.hcl is committed (multi-platform) — see ADR-0011
terraform.tfstate
terraform.tfstate.*
node_modules/
data/exports/*.csv
data/exports/*.json
```

> Note: `.terraform.lock.hcl` **is committed** (multi-platform hashes) for reproducible, verifiable
> provider locking — the Cell's primary supply-chain pin. This supersedes the earlier "may be ignored
> initially" stance; see [ADR-0011](docs/adr/0011-commit-terraform-lock-file.md).

---

## 8. Scalability & Performance

### 8.1 Docker → Kubernetes mapping

The Cell is cluster-ready: a second Terraform module (`infra/terraform/k8s/`) maps each resource to
Kubernetes, reusing the same variables as ConfigMaps/Secrets.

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

Planned future structure:

```text
infra/terraform/k8s/
├── providers.tf      ├── secrets.tf     ├── minio.tf     ├── web.tf
├── versions.tf       ├── postgres.tf    ├── ollama.tf    ├── ingress.tf
├── variables.tf      ├── redis.tf       ├── api.tf       └── outputs.tf
├── namespace.tf      ├── configmaps.tf  ├── worker.tf
```

### 8.2 Scaling characteristics

- **Stateless services (`web`, `api`, `worker`)** scale **horizontally** — add replicas behind a
  Service. The `worker` is the natural scale-out point for AI throughput because inference dominates
  latency; the Redis queue absorbs bursts.
- **Stateful services (`postgres`, `minio`)** use StatefulSets/PVCs or managed equivalents
  (managed Postgres, external S3) in cluster/cloud phases.
- **Inference (`ollama`)** is the heaviest workload; it can be scaled independently, moved to
  GPU-backed nodes, or replaced via the inference adapter with vLLM / llama.cpp / a hosted
  OpenAI-compatible endpoint without changing domain code.

### 8.3 Performance notes (POC)

- The async queue keeps API p95 latency independent of model speed.
- pgvector similarity runs in the primary DB — adequate at POC volumes; isolate or index more
  aggressively as data grows.
- Object artifacts bypass the relational DB, keeping row sizes small and queries fast.

---

## 9. Change Management

Architectural changes are tracked with the
**[Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/)** convention.
Structural code changes use `refactor:`, new capabilities use `feat:`, and updates to this document
use `docs(architecture): …`. Breaking changes are flagged with `!` and a `BREAKING CHANGE:` footer.
See the [Commit Conventions](./README.md#commit-conventions) section of the README for the full
reference.
