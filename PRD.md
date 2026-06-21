# VillageOS Cell — Product Requirements Document (PRD)

**Document type:** Product Requirements Document
**Product:** VillageOS Cell v0.1 (Terraform Edition)
**Stage:** Proof of Concept (POC) / Research Platform
**Related documents:** [README.md](./README.md) · [SPECIFICATION.md](./SPECIFICATION.md) · [ARCHITECTURE.md](./ARCHITECTURE.md)

---

## 1. Purpose

VillageOS Cell exists to **prove a thesis**, not (yet) to ship a finished product:

> Claims + Proofs + AI Steward can make collective coordination visible, measurable, and actionable.

It is the smallest possible technical proof that a community can transform fragmented conversation
into **verifiable coordination objects** (claims, proofs, decisions, projects) and **measurable
coordination signals** (metrics, CCI-v0) — running entirely on local infrastructure provisioned by
Terraform, and ready to scale toward Kubernetes.

---

## 2. Problem Statement

### 2.1 The macro problem

As AI becomes abundant, **intelligence stops being the bottleneck**. The new bottlenecks are:

```text
trust · coordination · collective decision making · governance · stewardship
```

The transition VillageOS researches is:

```text
Intelligence → Trust → Coordination → Stewardship → More Life
```

### 2.2 The concrete problem

In communities and teams, important conversations stay **fragmented**: needs, observations, and
proposals are scattered across chats and meetings. They rarely become **traceable, evidence-backed
decisions**, and there is no shared, measurable signal of how well the group is actually
coordinating. As a result:

- Claims are made but not backed by proof.
- Decisions happen implicitly, without a record or rationale.
- No one can see whether coordination capacity is improving or degrading over time.

VillageOS Cell makes coordination a **first-class, inspectable object** and attaches an AI Steward
that assists — but never replaces — human judgment.

---

## 3. Target Users & Personas

| Persona                  | Description                                       | Primary needs                                                  |
| ------------------------ | ------------------------------------------------- | -------------------------------------------------------------- |
| **Community Steward**    | Facilitates a group; curates claims and decisions | See coordination state at a glance; trust the record           |
| **Participant**          | A community member                                | Easily raise a claim and back it with proof                    |
| **Researcher**           | Studies coordination capacity                     | Reliable metrics, CCI-v0, exportable datasets                  |
| **Operator / Developer** | Runs and extends the Cell                         | Reproducible Terraform provisioning, local-first, simple stack |

---

## 4. Main Features

| ID  | Feature                    | Description                                                                                                                                                       |
| --- | -------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| F1  | **Claims**                 | Create, list, view, and update structured statements (needs, observations, proposals, risks, decision requests).                                                  |
| F2  | **Proofs**                 | Attach evidence (links, documents, images, measurements, testimony…) to claims; artifacts stored in MinIO.                                                        |
| F3  | **AI Steward**             | Async assistant that summarizes claims, flags missing proofs, suggests next actions, detects duplicates, and prepares decision support — always human-reviewable. |
| F4  | **Decisions & Projects**   | Record collective decisions with rationale and spin up microprojects from claims/decisions.                                                                       |
| F5  | **Coordination Ledger**    | Append-only `events` log capturing every important action.                                                                                                        |
| F6  | **Metrics & CCI-v0**       | Aggregate metrics plus an exploratory Coordination Capacity Index.                                                                                                |
| F7  | **Export**                 | Export the full dataset as JSON and CSV.                                                                                                                          |
| F8  | **Terraform Provisioning** | One command set (`make infra-*`) provisions the entire local Cell, cluster-ready by design.                                                                       |

---

## 5. Use Cases

### UC-1 — Raise a claim

_As a participant, I want to record a need so the group has a traceable object to act on._

1. User submits a claim via the web UI or `POST /claims`.
2. The claim is persisted; a `claim.created` event is recorded.
3. The AI Steward is automatically triggered.

### UC-2 — Back a claim with proof

_As a participant, I want to attach evidence so my claim becomes credible._

1. User attaches a proof (`POST /claims/:id/proofs`); artifacts go to MinIO.
2. A `proof.attached` event is recorded; `proof_to_claim_ratio` updates.

### UC-3 — Get AI Steward assistance

_As a steward, I want an AI summary and suggested next action so I can coordinate faster._

1. User requests analysis (`POST /claims/:id/ai/analyze`) or it runs on creation.
2. The worker calls Ollama and saves an `ai_insight` (with model provenance).
3. The steward reviews and accepts/edits/rejects the insight (human-in-the-loop).

### UC-4 — Reach and record a decision

_As a steward, I want to record a decision with rationale so it is auditable._

1. User records a decision (`POST /claims/:id/decisions`).
2. A `decision.created` event is recorded; the claim moves toward `decided`.

### UC-5 — Track a microproject

_As a steward, I want to turn a decision into a project so action is tracked._

1. User creates a project (`POST /projects`) linked to a claim.
2. Project progress feeds the `project_progress` submetric.

### UC-6 — Measure coordination capacity

_As a researcher, I want metrics and CCI-v0 so I can quantify coordination._

1. User opens the Dashboard or calls `GET /metrics` / `GET /metrics/coordination`.

### UC-7 — Export the dataset

_As a researcher, I want JSON/CSV exports so I can analyze data externally._

1. User exports via `GET /export/json` / `GET /export/csv`.

### UC-8 — Provision and tear down the Cell

_As an operator, I want reproducible infrastructure so anyone can run the Cell._

1. `make infra-init` → `make infra-up` → `make pull-models`.
2. `make infra-down` removes containers and network; volumes preserve data.

---

## 6. Scope

### 6.1 In scope (POC)

- The seven services (web, api, worker, postgres+pgvector, redis, minio, ollama).
- Terraform local-Docker provisioning with persistent volumes and deterministic names.
- The data model, REST API, AI Steward async flow, metrics/CCI-v0, and JSON/CSV export.
- A minimal web UI: Dashboard, Claims, Claim Detail, Metrics, Export.
- A documented Docker → Kubernetes mapping (design only).

### 6.2 Out of scope (explicitly excluded unless requested later)

Docker Compose as primary orchestration, Kafka, blockchain, IPFS, service mesh, Istio, Vault, ArgoCD,
multi-region deployment, heavy observability stacks, excessive microservices, and any flow where the
AI makes final decisions.

---

## 7. Acceptance Criteria

The POC is accepted when **both** checklists below pass (see [SPECIFICATION.md §10](./SPECIFICATION.md#10-acceptance-criteria)).

### 7.1 Infrastructure (Terraform)

| ID    | Criterion                                                                  |
| ----- | -------------------------------------------------------------------------- |
| AC-T1 | `terraform init`, `plan`, `apply`, `destroy` all succeed                   |
| AC-T2 | `apply` starts all seven containers with deterministic `villageos-*` names |
| AC-T3 | The `villageos-network` and the three volumes are created                  |
| AC-T4 | Postgres, MinIO, and Ollama data persist across container restarts         |
| AC-T5 | Terraform outputs web, api, minio, and ollama URLs                         |
| AC-T6 | `destroy` removes containers and network; volume behavior is documented    |

### 7.2 Application

| ID    | Criterion                                                                                         |
| ----- | ------------------------------------------------------------------------------------------------- |
| AC-A1 | `/health` returns ok                                                                              |
| AC-A2 | A user can create a claim, persisted in Postgres, recording `claim.created`                       |
| AC-A3 | The worker receives an async job, calls Ollama, saves an AI insight, records `ai_insight.created` |
| AC-A4 | A user can attach a proof, recording `proof.attached`                                             |
| AC-A5 | `/metrics` returns the proof-to-claim ratio; the dashboard displays metrics                       |
| AC-A6 | JSON and CSV export both work                                                                     |
| AC-A7 | Services restart without losing Postgres or MinIO data                                            |

---

## 8. Success Metrics

### 8.1 Demonstration success (qualitative)

The demo proves the product thesis if a fresh user can clone the repo and, within one session:
clone → `terraform.tfvars` → `make infra-init` → `make infra-up` → `make pull-models` → open the web
UI → create claims → attach proofs → receive AI Steward insights → see metrics → export the dataset →
`make infra-down`.

The narrative proof point:

> VillageOS can transform fragmented conversation into verifiable coordination objects and measurable
> coordination signals.

The technical proof point:

> Terraform can provision a complete local VillageOS Cell that is ready to evolve toward
> Kubernetes/k3s clustering.

### 8.2 Quantitative signals (from the metrics framework)

| Metric                                    | Meaning of success                                                |
| ----------------------------------------- | ----------------------------------------------------------------- |
| `proof_to_claim_ratio`                    | > 0 — claims are being backed by evidence                         |
| `verified_claim_coverage`                 | Increasing — claims reach `verified` status                       |
| `ai_insight_count`                        | > 0 — the AI Steward is producing reviewable insights             |
| `decision_count` / `project_count`        | > 0 — coordination produces concrete outcomes                     |
| `time_to_decision_avg_minutes`            | Computable and trending down                                      |
| `coordination_capacity_index_v0` (CCI-v0) | Computable from available submetrics; usable as a research signal |

### 8.3 Operational signals

- Reproducible provisioning across machines (idempotent `terraform apply`).
- Zero data loss across container restarts.

---

## 9. Roadmap

| Phase                                 | Description                                                                                |
| ------------------------------------- | ------------------------------------------------------------------------------------------ |
| **P0 — Local Docker Cell (this POC)** | Terraform + Docker provider; full vertical slice.                                          |
| **P1 — Kubernetes Cell**              | Terraform + Kubernetes provider on k3s/kind/k3d using the documented resource mapping.     |
| **P2 — Cloud (optional)**             | Terraform + cloud provider for an optional future deployment.                              |
| **P3 — Beyond POC**                   | Deeper metrics, richer AI Steward, governance features — only when explicitly prioritized. |

---

## 10. Product Principles

```text
Local-first.  Cloud-optional.  Cluster-ready.  Terraform-managed.
Evidence-based.  Human-in-the-loop.  Metrics-driven.  Research-oriented.
```

The AI Steward **supports** coordination; it never replaces collective decision making. Every AI
suggestion is reviewable, and every AI insight records its model provider and model name.

---

## 11. Change Management

Product and code changes are tracked with the
**[Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/)** convention, mapping
directly to semantic versioning (`fix` → PATCH, `feat` → MINOR, `BREAKING CHANGE` → MAJOR). New
product capabilities land as `feat` commits; PRD edits land as `docs(prd): …`. See the
[Commit Conventions](./README.md#commit-conventions) section of the README for full details.
