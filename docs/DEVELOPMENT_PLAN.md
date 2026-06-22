# VillageOS Cell — Development Plan

> **Status:** Approved for execution · **Version:** 1.0 · **Created:** 2026-06-21
> **Owner:** Solo developer (AI-assisted) · **Target release:** `v0.1.0` by **2026-09-13**
> **Companion documents:** [`README.md`](../README.md) · [`SPECIFICATION.md`](../SPECIFICATION.md) · [`PRD.md`](../PRD.md) · [`ARCHITECTURE.md`](../ARCHITECTURE.md)

This is the phase-by-phase engineering plan for building the **VillageOS Cell** proof of concept (POC). It translates the product and technical specifications into a sequential, executable program of work, with **unit testing, end-to-end (E2E) testing, code review, security review, and Conventional Commits** embedded into every phase from inception. It is written to be executed by a single AI-assisted developer, but the gates and standards scale to a larger team unchanged.

---

## Table of Contents

1. [Context & Purpose](#1-context--purpose)
2. [Executive Summary](#2-executive-summary)
3. [Guiding Principles & Definition of Done](#3-guiding-principles--definition-of-done)
4. [Team Structure & Resource Allocation](#4-team-structure--resource-allocation)
5. [Engineering Standards & Tooling Baseline](#5-engineering-standards--tooling-baseline)
6. [Security & Secure-Coding Integration](#6-security--secure-coding-integration)
7. [Testing Strategy](#7-testing-strategy)
8. [Quality Gates: Code Review, Security Review & Commit Policy](#8-quality-gates-code-review-security-review--commit-policy)
9. [Conventional Commits & Release Strategy](#9-conventional-commits--release-strategy)
10. [Implementation Phases (Sprints 0–6)](#10-implementation-phases-sprints-06)
11. [Milestones & Timeline](#11-milestones--timeline)
12. [Risk Assessment & Mitigation](#12-risk-assessment--mitigation)
13. [Success Metrics & Monitoring](#13-success-metrics--monitoring)
14. [Acceptance-Criteria Traceability](#14-acceptance-criteria-traceability)
15. [Roadmap Beyond the POC](#15-roadmap-beyond-the-poc)
16. [Appendices](#16-appendices)

---

## 1. Context & Purpose

### 1.1 What we are building

VillageOS Cell is a **minimal, local-first, cloud-optional, cluster-ready** POC that proves a single thesis:

> _Claims + Proofs + AI Steward can make collective coordination visible, measurable, and actionable._

The POC validates **one vertical slice end-to-end**:

```
Claim → Proof → AI Steward → Metrics → Dashboard → Export
```

It runs entirely on a laptop, provisioned by **Terraform** (not Docker Compose) so the same declarative model can later migrate to Kubernetes (k3s/kind/k3d) and the cloud. The Cell is composed of **seven services**:

| Layer                     | Service                | Container            | Port      | Role                                               |
| ------------------------- | ---------------------- | -------------------- | --------- | -------------------------------------------------- |
| Interface                 | `web`                  | `villageos-web`      | 3000      | Dashboard, Claims, Metrics, Export UI              |
| Core                      | `api`                  | `villageos-api`      | 8080      | Domain logic, persistence, events, metrics, export |
| Coordination Intelligence | `worker`               | `villageos-worker`   | —         | AI Steward async worker                            |
| Core                      | `postgres` (+pgvector) | `villageos-postgres` | 5432      | Canonical state + embeddings                       |
| Coordination Intelligence | `redis`                | `villageos-redis`    | 6379      | AI job queue                                       |
| Evidence                  | `minio`                | `villageos-minio`    | 9000/9001 | S3-compatible proof artifacts                      |
| Coordination Intelligence | `ollama`               | `villageos-ollama`   | 11434     | Local LLM inference                                |

### 1.2 Starting point

This is a **greenfield, documentation-first repository**. Today it contains only the specification documents and a single `docs:` commit — there is **no application code, Terraform, schema, test, or CI** yet. Everything in Sections 10–11 is to be built from zero.

### 1.3 Purpose of this document

This plan is the **single source of truth for how the Cell is built**: the order of work, who/what does it, how quality and security are enforced, how progress is measured, and how each commit is gated. Read Sections 3–9 once to internalize the working agreement; then execute Section 10 sprint by sprint, using Sections 11–14 to track progress and verify completion.

---

## 2. Executive Summary

| Dimension          | Summary                                                                                                                                                                                 |
| ------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Goal**           | Ship a working VillageOS Cell POC (`v0.1.0`) that satisfies every acceptance criterion in `PRD.md` and `SPECIFICATION.md`.                                                              |
| **Approach**       | 7 sequential sprints (Sprint 0–6), test-first, with mandatory review/security/commit gates per change.                                                                                  |
| **Duration**       | ~12 weeks: **2026-06-22 → 2026-09-13**.                                                                                                                                                 |
| **Team**           | One AI-assisted developer; review and security "roles" fulfilled by AI agents plus automated CI gates.                                                                                  |
| **Tech**           | Terraform ≥ 1.7.0 (`kreuzwerker/docker ~> 3.0`), Node.js 20 (Fastify), PostgreSQL 16 + pgvector, Redis 7, MinIO, Ollama (`llama3.2`, `nomic-embed-text`), Next.js Shadcn UI / tailwind. |
| **Quality model**  | Test pyramid (unit → integration → contract → IaC → E2E); ≥ 80% coverage on domain logic; **no commit merges unless all tests pass and both AI reviews are clean.**                     |
| **Security model** | NIST SSDF backbone; OWASP Top 10 / API Top 10 / **LLM Top 10**; IaC scanning (tfsec/checkov/trivy); secret scanning (gitleaks); SAST/SCA/DAST in CI.                                    |
| **Versioning**     | Conventional Commits 1.0.0 → SemVer, enforced by commitlint, released via release-please.                                                                                               |

**Seven milestones:** M0 Governance ready · M1 Cell provisions via Terraform · M2 Data layer + claims API · M3 Full API + metrics/CCI-v0 · M4 AI Steward operational · M5 Web UI complete · M6 `v0.1.0` released.

---

## 3. Guiding Principles & Definition of Done

### 3.1 Principles (inherited from the product docs)

```
Local-first.  Cloud-optional.  Cluster-ready.  Terraform-managed.
Evidence-based.  Human-in-the-loop.  Metrics-driven.  Research-oriented.
```

Plus the engineering principles this plan adds:

- **Secure by default** — security controls are written _with_ each feature, never bolted on later.
- **Test-first** — a failing test exists before the implementation that makes it pass.
- **Boring technology** — prefer the smallest proven tool; honor the exclusions in `ARCHITECTURE.md` (no Kafka, blockchain, IPFS, service mesh, Istio, Vault, ArgoCD, multi-region, heavy observability).
- **The AI Steward assists, it never decides** — every AI output is human-reviewable and records its model provenance (`model_provider`, `model_name`, `prompt_version`).
- **Every commit is releasable** — `main` is always green and deployable.

### 3.2 Definition of Done (per change — the universal gate)

A unit of work is **Done** only when **all** boxes are checked. This checklist is the contract enforced in Section 8.

- [ ] Acceptance criterion / requirement it satisfies is named (FR-#, NFR-#, AC-#).
- [ ] Tests written **first**, now passing locally (unit + relevant integration/E2E).
- [ ] Coverage gate met (≥ 80% domain logic; no decrease on touched files).
- [ ] `terraform fmt` / `prettier` / `eslint` / `tflint` clean.
- [ ] Secret scan (gitleaks) clean; no `.env` / `*.tfvars` / state staged.
- [ ] **AI code review** performed and findings resolved.
- [ ] **AI security review** performed and findings resolved (or risk-accepted in writing).
- [ ] CI pipeline green (tests + SAST + SCA + IaC scan, plus DAST where applicable).
- [ ] Commit message is a valid Conventional Commit with correct type/scope.
- [ ] Relevant doc updated (`README`, ADR, changelog auto-generated).

---

## 4. Team Structure & Resource Allocation

The Cell is built by **one developer working with AI assistance**. The classic engineering roles still exist as _responsibilities_ — they are fulfilled by the human, by specialized AI agents, or by automated tooling. The table makes the substitution explicit so that no quality role is silently skipped.

### 4.1 Responsibility (RACI-style) matrix

| Responsibility               | Fulfilled by                 | Mechanism                                                                       |
| ---------------------------- | ---------------------------- | ------------------------------------------------------------------------------- |
| **Architecture / decisions** | Human dev                    | ADRs in `docs/adr/`, anchored to `ARCHITECTURE.md`                              |
| **Implementation**           | Human dev (AI pair)          | Feature branches, TDD inner loop                                                |
| **Code review**              | **AI code-reviewer agent**   | Reviews each diff against this plan + standards before merge; human adjudicates |
| **Security review**          | **AI security-review agent** | Per-change review for OWASP/API/LLM/IaC issues; gates merge                     |
| **QA / test engineering**    | Human dev + CI               | Test-first authoring; CI runs the full pyramid                                  |
| **DevOps / IaC**             | Human dev                    | Terraform module + Makefile + CI workflows                                      |
| **Release management**       | Automation                   | commitlint + release-please cut changelog/tags                                  |
| **Dependency stewardship**   | Automation                   | Dependabot/Renovate + SCA scans                                                 |

> **Why this works:** the _gates_ (Section 8), not headcount, guarantee quality. A solo developer cannot be their own impartial reviewer, so the AI review agents and CI provide the independent second opinion that a team would otherwise supply. Every gate is automated or agent-driven and therefore enforced consistently.

### 4.2 Skill requirements (for the human in the loop)

| Skill                                                   | Used in     | Depth   |
| ------------------------------------------------------- | ----------- | ------- |
| Terraform + `kreuzwerker/docker` provider               | Sprint 1    | Core    |
| Docker (networks, volumes, images, healthchecks)        | Sprint 1+   | Core    |
| Node.js 20, Fastify, async patterns                     | Sprints 2–4 | Core    |
| SQL + PostgreSQL 16 + pgvector                          | Sprints 2–4 | Core    |
| Redis queues / worker patterns                          | Sprint 4    | Working |
| LLM integration & prompt safety (Ollama)                | Sprint 4    | Working |
| Next.js Shadcn UI / tailwind                            | Sprint 5    | Core    |
| CI/CD, security tooling (tfsec, Semgrep, ZAP, gitleaks) | Sprint 0+   | Working |

### 4.3 AI agents & "superpowers" used as review gates

| Agent / capability           | Purpose                                                          | When invoked                                   |
| ---------------------------- | ---------------------------------------------------------------- | ---------------------------------------------- |
| **Code-reviewer agent**      | Reviews diffs against the plan, conventions, and correctness     | Before every merge to `main`                   |
| **Security-review agent**    | OWASP Top 10 / API Top 10 / LLM Top 10 / IaC misconfig / secrets | Before every merge; deep pass each sprint exit |
| **AI pair (implementation)** | Drafting, refactoring, test generation                           | Continuously during implementation             |

---

## 5. Engineering Standards & Tooling Baseline

### 5.1 Technology stack (fixed by the specs)

- **IaC:** Terraform ≥ 1.7.0, provider `kreuzwerker/docker ~> 3.0`, GNU Make wrapper.
- **Runtime:** Node.js 20+ for `api` and `worker`; **Fastify** as the HTTP framework (lightweight, schema-first — pairs naturally with the contract-testing approach; Express is an acceptable substitute).
- **Datastore:** PostgreSQL 16 + pgvector; plain SQL migrations (`infra/sql/001_init.sql`).
- **Queue:** Redis 7.
- **Object storage:** MinIO (S3-compatible), bucket `proofs`.
- **Inference:** Ollama (`llama3.2` chat, `nomic-embed-text` embeddings), behind an **inference adapter** (NFR-9) so llama.cpp / vLLM / OpenAI-compatible backends are drop-in.
- **Web:** Next.js Shadcn UI / tailwind (minimal UI is acceptable per the spec).

### 5.2 Quality & security toolchain

| Concern                  | Tool(s)                                                    | Stage                 |
| ------------------------ | ---------------------------------------------------------- | --------------------- |
| Formatting               | `prettier` (JS/TS), `terraform fmt`                        | pre-commit            |
| Linting                  | `eslint` (+ `eslint-plugin-security`), `tflint`            | pre-commit + CI       |
| Unit / integration tests | **Vitest** + **Supertest** + **Testcontainers**            | pre-push + CI         |
| Contract tests           | JSON Schema / Zod validation against `SPECIFICATION.md` §8 | CI                    |
| IaC security             | **tfsec**, **checkov**, **trivy config**                   | CI (Sprint 1+)        |
| Container/image scan     | **trivy image**                                            | CI                    |
| Secret scanning          | **gitleaks** (+ `detect-secrets` baseline)                 | pre-commit + CI       |
| SAST                     | **Semgrep** + **CodeQL**                                   | CI                    |
| SCA / dependencies       | `npm audit`, **OSV-Scanner**, Dependabot/Renovate          | CI + scheduled        |
| DAST                     | **OWASP ZAP** (baseline scan vs. running `api`)            | CI (Sprint 5–6)       |
| SBOM                     | **Syft** → CycloneDX                                       | Release               |
| Commit lint              | **commitlint** (`@commitlint/config-conventional`)         | pre-commit (msg) + CI |
| E2E                      | **Playwright** + `scripts/test-flow.sh`                    | Sprint 5–6 + CI       |
| Coverage                 | Vitest coverage (c8), threshold-gated                      | CI                    |

### 5.3 Repository conventions

- Branching: **trunk-based** with short-lived branches `feat/<scope>-<slug>`, `fix/<scope>-<slug>`, `chore/<scope>-<slug>`. Squash-merge to `main` via PR. `main` is protected.
- Directory layout follows `README.md` (`apps/{web,api,worker}`, `infra/{sql,terraform}`, `data/exports`, `scripts/`, root `Makefile`).
- ADRs live in `docs/adr/NNNN-title.md`, seeded from `ARCHITECTURE.md` ADR-1…ADR-6.

---

## 6. Security & Secure-Coding Integration

Security is **not a phase** — it is a property maintained continuously. The backbone is the **NIST Secure Software Development Framework (SSDF, SP 800-218)**: prepare the organization (Sprint 0), protect the software (every commit), produce well-secured software (every feature), and respond to vulnerabilities (SCA/scheduled scans).

### 6.1 Standards-to-phase matrix

| Standard / practice                   | Where it applies      | Concrete controls                                                                                         |
| ------------------------------------- | --------------------- | --------------------------------------------------------------------------------------------------------- |
| **NIST SSDF (SP 800-218)**            | All phases            | Governance, secure defaults, toolchain, provenance                                                        |
| **OWASP Top 10 (2021)**               | API (S2–S3), Web (S5) | Injection, broken access control, security misconfig, SSRF                                                |
| **OWASP API Security Top 10**         | API (S2–S4)           | Object-level authz, mass assignment, resource limits                                                      |
| **OWASP Top 10 for LLM Applications** | AI Steward (S4)       | LLM01 prompt injection, LLM02 insecure output handling, LLM06 sensitive-info disclosure, model provenance |
| **CIS Docker Benchmark**              | IaC (S1)              | Non-root containers, no privileged, pinned image digests, healthchecks, read-only FS where possible       |
| **CIS PostgreSQL Benchmark**          | Data (S2)             | Least-privilege DB role, no default creds, restricted network exposure                                    |
| **12-Factor config**                  | All                   | Config via env/`tfvars`; only `*.example` committed                                                       |
| **Supply-chain (SLSA-aware)**         | All                   | Lockfiles, pinned providers/images, SBOM, dependency scanning                                             |

### 6.2 Lightweight threat model (POC scope)

| Asset                                      | Threat                                     | Control                                                                                                                                        |
| ------------------------------------------ | ------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------- |
| Secrets (`.env`, `*.tfvars`, TF state)     | Accidental commit / leakage                | `.gitignore` + gitleaks pre-commit + CI; only `*.example` tracked                                                                              |
| `claims`/`proofs` (untrusted text & files) | SQL injection, stored XSS                  | Parameterized queries, output encoding in `web`, input validation (Zod)                                                                        |
| AI Steward prompts                         | **Prompt injection** from claim/proof text | Treat claim text as untrusted data, not instructions; system-prompt isolation; output is advisory + human-reviewed; never execute model output |
| Ollama endpoint                            | Exposure beyond localhost                  | Bind to internal network only; never publish externally                                                                                        |
| MinIO                                      | Unauthenticated access                     | Credentials required; console not exposed publicly; bucket not public                                                                          |
| Proof artifacts                            | Malicious uploads                          | Type/size validation; store by `uri`; no server-side execution                                                                                 |
| Events ledger                              | Tampering                                  | Append-only by convention; writes only via `api`/`worker`                                                                                      |

### 6.3 Secrets management (non-negotiable)

- Real secrets live only in `.env` and `terraform.tfvars`, which are **git-ignored**. Only `.env.example` and `terraform.tfvars.example` are committed.
- `.gitignore` (hardened in Sprint 0) covers `.env`, `*.tfvars`, `.terraform/`, `terraform.tfstate*`, `node_modules/`, `data/exports/*.json|csv`.
- gitleaks runs pre-commit (block) and in CI (fail). A `detect-secrets` baseline catches drift.

### 6.4 AI-specific governance (FR-20…FR-23)

- Every `ai_insight` records `model_provider`, `model_name`, `prompt_version`.
- Every insight carries `human_review_status ∈ {pending, accepted, rejected, edited}` and remains human-reviewable.
- The AI Steward **SHALL NOT** make final decisions (FR-22) — enforced in code (no decision-writing path from the worker) and verified by test.

---

## 7. Testing Strategy

Testing is embedded into **every** phase via a strict test-first loop. No phase is a "testing phase"; testing is continuous.

### 7.1 The test pyramid (and where each layer lives)

```
            ▲  fewer, slower, higher-confidence
            │   ┌────────────────────────────────┐
            │   │  E2E (Playwright + test-flow.sh)│  full vertical slice
            │   ├────────────────────────────────┤
            │   │  IaC tests (validate/tflint/    │  Terraform lifecycle
            │   │  tfsec/checkov, opt. Terratest) │
            │   ├────────────────────────────────┤
            │   │  Contract tests (API ⇄ spec §8) │  endpoint schemas
            │   ├────────────────────────────────┤
            │   │  Integration (Testcontainers:   │  api⇄pg, worker⇄redis,
            │   │  postgres, redis, minio)        │  api⇄minio
            │   ├────────────────────────────────┤
            │   │  Unit (Vitest)                  │  domain logic, CCI math
            │   └────────────────────────────────┘
            │  more, faster, broader
```

### 7.2 Layer responsibilities

| Layer           | Scope                                                                                                                                         | Tooling                                 | Gate                                   |
| --------------- | --------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------- | -------------------------------------- |
| **Unit**        | Pure domain logic: claim lifecycle, **CCI-v0 submetric math & null-handling**, event construction, inference-adapter contract (Ollama mocked) | Vitest                                  | pre-push + CI; ≥ 80% on domain modules |
| **Integration** | Real Postgres/Redis/MinIO via **Testcontainers**; API↔DB, worker↔queue, artifact upload                                                       | Vitest + Testcontainers                 | CI (per PR)                            |
| **Contract**    | Each of the 19 endpoints matches `SPECIFICATION.md` §8 request/response shapes                                                                | Vitest + JSON Schema/Zod                | CI                                     |
| **IaC**         | `terraform validate`, `tflint`, `tfsec`, `checkov`; optional **Terratest** apply→assert→destroy                                               | Terraform CLI + scanners                | CI (Sprint 1+)                         |
| **E2E**         | Full slice through the **UI** and via **HTTP**: create claim → attach proof → AI insight appears → metrics update → export                    | **Playwright** + `scripts/test-flow.sh` | Sprint 5–6 + nightly CI                |

### 7.3 Per-phase embedding (unit + E2E from inception)

Every sprint applies this inner loop, so unit and E2E coverage grow with the code:

1. **Derive tests from acceptance criteria** (AC-T#/AC-A#, FR-#) — write them failing first.
2. **Unit tests** accompany each domain function the moment it is created.
3. **Integration/contract tests** accompany each endpoint or queue interaction.
4. **E2E tests** are added as soon as a user-visible path exists (UI from Sprint 5; a script-level E2E smoke from Sprint 2 via `test-flow.sh` that grows each sprint).
5. **Regression safety:** the full suite runs in CI on every PR; `main` stays green.

### 7.4 Coverage & exit criteria

- Domain-logic coverage ≥ **80%** (lines + branches); CCI-v0 math ≥ **95%** (it is the research signal).
- Each sprint exits only when its mapped acceptance criteria (Section 14) pass as automated tests.
- The `v0.1.0` E2E suite asserts the entire `Claim → … → Export` slice end-to-end against a Terraform-provisioned Cell.

---

## 8. Quality Gates: Code Review, Security Review & Commit Policy

This is the enforcement core of the plan. **No code reaches `main` without passing every gate below, in order.** Tests must pass _before_ code can be committed and again _before_ it can merge.

### 8.1 The gate sequence (runs for every change)

```
   write tests (fail) → implement (green)
        │
        ▼
┌─────────────────────────────────────────────────────────────┐
│ GATE 1 — Pre-commit hook (local, blocking)                  │
│   • prettier / terraform fmt   • eslint / tflint             │
│   • gitleaks secret scan       • commitlint (message)        │
└─────────────────────────────────────────────────────────────┘
        │ (commit allowed only if clean)
        ▼
┌─────────────────────────────────────────────────────────────┐
│ GATE 2 — Pre-push hook (local, blocking)                    │
│   • UNIT TESTS MUST PASS  (no green, no push)               │
└─────────────────────────────────────────────────────────────┘
        │
        ▼  open Pull Request
┌─────────────────────────────────────────────────────────────┐
│ GATE 3 — AI Code Review (agent, blocking merge)            │
│   • diff vs. this plan + conventions + correctness          │
│   • findings resolved or explicitly dismissed with reason   │
└─────────────────────────────────────────────────────────────┘
        │
        ▼
┌─────────────────────────────────────────────────────────────┐
│ GATE 4 — AI Security Review (agent, blocking merge)       │
│   • OWASP Top 10 / API Top 10 / LLM Top 10 / IaC / secrets │
│   • High/Critical findings MUST be fixed before merge       │
└─────────────────────────────────────────────────────────────┘
        │
        ▼
┌─────────────────────────────────────────────────────────────┐
│ GATE 5 — CI pipeline (automated, blocking via branch prot.) │
│   • full test suite (unit+integration+contract+IaC)         │
│   • SAST (Semgrep/CodeQL) • SCA (npm audit/OSV)             │
│   • IaC scan (tfsec/checkov/trivy) • DAST (S5–S6)          │
│   • ALL CHECKS GREEN REQUIRED                                │
└─────────────────────────────────────────────────────────────┘
        │
        ▼  squash-merge → release-please updates changelog/tag
```

**Gate ordering is strict and fail-closed:** a failure at any gate blocks every downstream gate. In particular, **tests must pass before code can be committed/pushed (Gate 2)** — a red test never reaches code review, security review, or CI, and no PR is opened until the local suite is green. This makes "tests pass before commit" a mechanical precondition, not a guideline.

### 8.2 Enforcement mechanics

- **Pre-commit / pre-push hooks** via **Husky** + **lint-staged** (config landed in Sprint 0). These make "tests must pass before commit/push" a mechanical guarantee, not a guideline.
- **Branch protection on `main`:** require PR, require all status checks green, no force-push, no direct commits, linear history.
- **AI review gates** are run on each PR; their output is attached to the PR. The human adjudicates dismissals and records the reason — preserving the human-in-the-loop principle even for engineering decisions.
- **CI** mirrors the local gates so nothing depends on local discipline alone.

### 8.3 What blocks a merge

| Finding                                   | Action                                                                     |
| ----------------------------------------- | -------------------------------------------------------------------------- |
| Any failing test                          | **Block.** Fix before merge.                                               |
| Coverage below threshold on touched files | **Block.** Add tests.                                                      |
| gitleaks / secret detected                | **Block.** Purge and rotate.                                               |
| Semgrep/CodeQL High or Critical           | **Block.** Remediate.                                                      |
| tfsec/checkov High or Critical            | **Block.** Remediate or document a justified `#nosec`/skip with rationale. |
| SCA High/Critical with a fix available    | **Block.** Upgrade.                                                        |
| Security-review agent High/Critical       | **Block.** Fix or formal risk-accept (rare, written).                      |
| Code-review agent correctness finding     | **Block** until resolved/dismissed-with-reason.                            |
| Invalid Conventional Commit               | **Block** at commitlint.                                                   |

---

## 9. Conventional Commits & Release Strategy

The project follows **[Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/)**, enforced by tooling and mapped to Semantic Versioning.

### 9.1 Message format

```
<type>[optional scope][!]: <description>

[optional body]

[optional footer(s)]
```

### 9.2 Types and scopes (from `README.md`)

**Types:** `feat`, `fix`, `docs`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`, `revert`.

**Scopes:** `web`, `api`, `worker`, `infra`, `terraform`, `sql`, `scripts`, `docs`, `metrics`, `ai`.

### 9.3 SemVer mapping

| Commit                               | Version bump    |
| ------------------------------------ | --------------- |
| `fix:`                               | PATCH (`0.0.x`) |
| `feat:`                              | MINOR (`0.x.0`) |
| `feat!:` / `BREAKING CHANGE:` footer | MAJOR (`x.0.0`) |

During the POC the project stays in `0.y.z`; the POC ships as **`v0.1.0`** at Sprint 6.

### 9.4 Enforcement & automation

- **commitlint** (`@commitlint/config-conventional`) validates messages at the `commit-msg` hook and in CI.
- **release-please** (or semantic-release) parses merged commits to auto-generate `CHANGELOG.md`, bump the version, and tag releases. (`semantic-release` is an acceptable alternative.)
- Branch names mirror commit types: `feat/api-claims-endpoint`, `fix/infra-postgres-restart`.

### 9.5 Worked examples (one representative per sprint)

```
chore(repo): add commitlint, husky and pre-commit secret scanning      # Sprint 0
feat(terraform): provision villageos-network, volumes and 7 containers  # Sprint 1
feat(sql): add initial schema with persons, claims, events, ai_insights # Sprint 2
feat(api): add POST /claims and record claim.created event              # Sprint 2
feat(metrics): compute CCI-v0 from available submetrics                 # Sprint 3
feat(worker): call Ollama via inference adapter and persist ai_insight  # Sprint 4
feat(web): add claim detail view with proofs, insights and events       # Sprint 5
test(e2e): assert full claim→proof→insight→metrics→export slice         # Sprint 6
```

Breaking change example:

```
feat(api)!: rename claim status `validated` to `verified`

BREAKING CHANGE: clients relying on the `validated` status must update to `verified`.
```

---

## 10. Implementation Phases (Sprints 0–6)

Every sprint below runs the **same inner loop** (Section 7.3) and exits only through the **gate sequence** (Section 8). Dates are in Section 11. Each sprint lists: **Goal → Deliverables → Dependencies → Embedded tests → Security focus → Exit criteria → Example commits.**

---

### Sprint 0 — Foundation & Governance · _Jun 22 – Jun 28, 2026_

**Goal:** Make the repository safe and self-enforcing before any feature code exists. Stand up the gates so that every later commit is automatically governed.

**Deliverables**

- Hardened `.gitignore` (secrets, state, exports, `node_modules`).
- `.env.example` and (placeholder) `infra/terraform/local-docker/terraform.tfvars.example`.
- **Husky + lint-staged** pre-commit/pre-push/commit-msg hooks.
- **commitlint** config; **gitleaks** + `detect-secrets` baseline.
- **CI skeleton** (GitHub Actions): lint, secret-scan, commitlint, placeholder test job, SAST (Semgrep), SCA (OSV/npm audit).
- Branch protection on `main`; `PULL_REQUEST_TEMPLATE.md` encoding the DoD; `CODEOWNERS`; ADR template + ADR-0001…0006 imported from `ARCHITECTURE.md`.
- `CONTRIBUTING.md` summarizing the gates and commit conventions.

**Dependencies:** none (entry point).

**Embedded tests:** CI smoke (workflow runs green on an empty change); commitlint unit test (a bad message is rejected); a deliberately planted fake secret is caught by gitleaks in a dry run.

**Security focus:** NIST SSDF "prepare the organization"; secrets hygiene; supply-chain baseline (Dependabot/Renovate enabled).

**Exit criteria:** A trivial PR cannot merge unless hooks + CI are green; a bad commit message and a planted secret are both blocked. **M0 reached.**

**Example commits:** `chore(repo): harden .gitignore for secrets and tf state` · `ci(repo): add lint, secret-scan and commitlint workflow` · `docs(repo): add CONTRIBUTING and PR template with DoD`.

---

### Sprint 1 — Terraform IaC (local-docker) · _Jun 29 – Jul 12, 2026_

**Goal:** Provision the entire seven-service Cell reproducibly with Terraform (NFR-1, NFR-2) — the technical proof point of the POC.

**Deliverables**

- `infra/terraform/local-docker/`: `versions.tf`, `providers.tf`, `variables.tf`, `main.tf` (network `villageos-network`; volumes `postgres_data`, `minio_data`, `ollama_models`; images; 7 containers with deterministic `villageos-*` names, restart policies, healthchecks), `outputs.tf` (`web_url`, `api_url`, `minio_console_url`, `ollama_url`), `terraform.tfvars.example`.
- Root `Makefile` (`infra-init/plan/up/down`, `pull-models`, `logs-*`, `db`, `test-flow`).
- `scripts/pull-models.sh`, `scripts/db.sh`, and a first `scripts/test-flow.sh` stub.

**Dependencies:** Sprint 0 gates.

**Embedded tests:** `terraform validate` + `tflint`; **tfsec/checkov/trivy config** in CI; container naming, volume creation, and output URLs asserted; persistence verified by restart (data survives) — optionally automated with **Terratest** (apply → assert → destroy). Maps to **AC-T1…AC-T6**.

**Security focus:** CIS Docker Benchmark (non-root, pinned image digests, no privileged, least exposure), Ollama/MinIO not publicly exposed, IaC scanners wired into CI.

**Exit criteria:** `make infra-init && make infra-up` brings up all 7 containers; outputs print the service URLs; `make infra-down` tears down; Postgres/MinIO/Ollama data persists across restart; IaC scans clean. **M1 reached.**

**Example commits:** `feat(terraform): add docker network, volumes and provider pinning` · `feat(infra): add Makefile targets for cell lifecycle` · `build(terraform): pin kreuzwerker/docker to ~> 3.0`.

---

### Sprint 2 — Data Layer + API Core · _Jul 13 – Jul 26, 2026_

**Goal:** Stand up the canonical schema and the first slice of the API: health, claims, and the events ledger (FR-1…FR-5, FR-28…FR-29).

**Deliverables**

- `infra/sql/001_init.sql`: tables `persons`, `claims`, `proofs`, `decisions`, `projects`, `events`, `ai_insights` (+ pgvector extension), with the type/status enums from `SPECIFICATION.md`.
- `apps/api` Fastify scaffold + Dockerfile; `GET /health`, `GET /ready`.
- Claims: `POST /claims`, `GET /claims`, `GET /claims/:id`, `PATCH /claims/:id`.
- Append-only events on every mutation (`claim.created`, `status.changed`).
- Input validation (Zod) and parameterized queries throughout.

**Dependencies:** Sprint 1 (a running Postgres + network).

**Embedded tests:** unit (claim lifecycle transitions, event construction); integration (Testcontainers Postgres — claim persists, event recorded); contract (claims endpoints match spec §8); `test-flow.sh` grows to create a claim and read it back. Maps to **AC-A1, AC-A2**.

**Security focus:** OWASP Top 10 (injection, access control, security misconfig), CIS PostgreSQL (least-privilege role, no default creds), input validation, error handling without leakage.

**Exit criteria:** `/health` returns ok; a claim is created and persisted with a `claim.created` event; all claims endpoints honor the contract. **M2 reached.**

**Example commits:** `feat(sql): add initial schema and pgvector extension` · `feat(api): add health and readiness probes` · `feat(api): add claims CRUD with event ledger writes`.

---

### Sprint 3 — API: Proofs, Decisions, Projects, Metrics & Export · _Jul 27 – Aug 9, 2026_

**Goal:** Complete the API surface — evidence, governance objects, the metrics framework with **CCI-v0**, and dataset export (FR-6…FR-16, FR-24…FR-27).

**Deliverables**

- Proofs: `POST /claims/:id/proofs` (artifact → MinIO, row references by `uri`), `GET /claims/:id/proofs`; `proof.attached` event.
- Decisions: `POST /claims/:id/decisions`, `GET /decisions`; `decision.created` event.
- Projects: `POST /projects`, `GET /projects`, `PATCH /projects/:id`; `project.created` event.
- Metrics: `GET /metrics` (11-field object), `GET /metrics/coordination`, **CCI-v0** computed from available submetrics (null-safe per FR-26).
- Export: `GET /export/json`, `GET /export/csv` → `data/exports/`.

**Dependencies:** Sprint 2 (claims, events, schema); MinIO (Sprint 1).

**Embedded tests:** unit (**CCI-v0 submetric math + null-handling ≥ 95% coverage**, proof-to-claim ratio); integration (MinIO upload via Testcontainers, export round-trip); contract (all remaining endpoints). Maps to **AC-A4, AC-A5, AC-A6**.

**Security focus:** API Security Top 10 (object-level authz, mass-assignment guards, resource limits on uploads), file-type/size validation, MinIO credentials, no public bucket.

**Exit criteria:** proofs attach and persist artifacts; `/metrics` returns the proof-to-claim ratio and a computable CCI-v0; JSON and CSV export both work. **M3 reached.**

**Example commits:** `feat(api): attach proofs and store artifacts in MinIO` · `feat(metrics): add aggregate metrics and CCI-v0` · `feat(api): add JSON and CSV dataset export`.

---

### Sprint 4 — AI Steward Worker · _Aug 10 – Aug 23, 2026_

**Goal:** Deliver the asynchronous, human-in-the-loop AI Steward (FR-17…FR-23) — the coordination-intelligence core.

**Deliverables**

- `apps/worker` + Dockerfile; Redis consumer; `api` enqueues jobs on claim creation and on `POST /claims/:id/ai/analyze`.
- **Inference adapter** (NFR-9) abstracting Ollama (chat + embeddings), swappable for llama.cpp/vLLM/OpenAI-compatible.
- Worker persists `ai_insights` with `model_provider`, `model_name`, `prompt_version`, `human_review_status=pending`; writes `ai_insight.created` events.
- `GET /claims/:id/ai-insights`; insight review (accept/reject/edit) path.
- Steward capabilities: claim summary, missing-proof detection, next-action suggestion, duplicate detection (pgvector), decision-support summary.

**Dependencies:** Sprint 2 (claims/events), Sprint 1 (Redis, Ollama); pgvector embeddings.

**Embedded tests:** unit (inference adapter with **Ollama mocked**, prompt-version recording, the **"worker cannot write a decision" invariant** for FR-22); integration (Redis enqueue→consume, end-to-end insight persisted with provenance); **LLM-security tests** — a claim containing injected instructions does not alter system behavior (LLM01) and model output is never executed (LLM02). Maps to **AC-A3**.

**Security focus:** **OWASP LLM Top 10** — prompt injection isolation, insecure-output-handling, sensitive-info disclosure; provenance + human-review enforcement; Ollama bound to the internal network only. **FR-22 ("the AI never decides") is enforced architecturally, not just by convention:** the worker has _no code path and no DB grant_ to write the `decisions` table — it may only insert into `ai_insights`/`events`. Decisions are created exclusively through the human-driven `POST /claims/:id/decisions` endpoint. This invariant is asserted by an automated test (the worker's DB role is denied `INSERT` on `decisions`).

**Exit criteria:** creating a claim enqueues a job; the worker consumes it, calls Ollama, and saves an `ai_insight` with provenance and an `ai_insight.created` event; insights are human-reviewable; the AI never writes a decision. **M4 reached.**

**Example commits:** `feat(worker): consume Redis jobs and call Ollama via adapter` · `feat(ai): persist ai_insight with model provenance and review status` · `test(ai): assert prompt-injection isolation and no-decision invariant`.

---

### Sprint 5 — Web UI · _Aug 24 – Sep 6, 2026_

**Goal:** Build the minimal but complete user interface (FR-30…FR-32): Dashboard, Claims, Claim Detail, Metrics, Export.

**Deliverables**

- `apps/web` (Next.js Shadcn UI / tailwind) + Dockerfile.
- **Dashboard** (metric cards + CCI-v0), **Claims** list/create, **Claim Detail** (title, description, status, proofs, decisions, AI insights, event history), **Metrics** screen, **Export** (JSON/CSV) actions.
- Output encoding everywhere claim/proof text is rendered.

**Dependencies:** Sprint 3 (metrics/export endpoints), Sprint 4 (insights endpoint), Sprint 2 (claims).

**Embedded tests:** component tests (Next.js Testing Library) per screen; **Playwright E2E** for each user path — create a claim in the UI, attach a proof, see an AI insight appear, view metrics, trigger an export. Maps to **AC-A5** (dashboard displays metrics).

**Security focus:** OWASP Top 10 for the frontend — XSS via output encoding, no secrets in client bundles, safe handling of artifact links; CSP where feasible.

**Exit criteria:** the full slice is operable from the browser; the dashboard shows live metrics and CCI-v0; Playwright E2E for each screen passes. **M5 reached.**

**Example commits:** `feat(web): add dashboard with metric cards and CCI-v0` · `feat(web): add claim detail with proofs, insights and events` · `test(e2e): cover claim creation and metrics view in the UI`.

---

### Sprint 6 — E2E Integration, Hardening & Release · _Sep 7 – Sep 13, 2026_

**Goal:** Prove the entire vertical slice on a freshly provisioned Cell, complete the security hardening pass, and ship `v0.1.0`.

**Deliverables**

- Full `scripts/test-flow.sh` (curl-based smoke) + comprehensive **Playwright E2E** asserting `Claim → Proof → AI Steward → Metrics → Dashboard → Export`.
- Restart/persistence E2E (no data loss across container restart — AC-A7).
- Deep **AI security-review** pass + **OWASP ZAP DAST** baseline against the running `api`.
- SBOM (Syft/CycloneDX); final docs sync (`README` walkthrough verified); `CHANGELOG.md`; **tag `v0.1.0`** via release-please.

**Dependencies:** Sprints 1–5 complete.

**Embedded tests:** full E2E vertical slice from a clean `terraform apply`; DAST; all **AC-A1…AC-A7** and **AC-T1…AC-T6** re-verified as automated checks.

**Security focus:** end-to-end review across all standards; DAST; dependency/SBOM audit; confirm no secrets, no public Ollama/MinIO exposure.

**Exit criteria:** a fresh clone runs `clone → tfvars → make infra-init → infra-up → pull-models → create claims → attach proofs → AI insights → metrics → export → infra-down` successfully; every acceptance criterion passes; `v0.1.0` is tagged. **M6 reached — POC delivered.**

**Example commits:** `test(e2e): assert full coordination slice on a fresh cell` · `fix(infra): ensure volumes persist data across restart` · `chore(release): cut v0.1.0`.

---

## 11. Milestones & Timeline

### 11.1 Schedule (anchored to a 2026-06-22 Monday start)

| Sprint                       | Window (2026)   | Length | Milestone                      | Deliverable signal                          |
| ---------------------------- | --------------- | ------ | ------------------------------ | ------------------------------------------- |
| 0 — Foundation & Governance  | Jun 22 – Jun 28 | 1 wk   | **M0** Governance ready        | Gates block bad commits/secrets             |
| 1 — Terraform IaC            | Jun 29 – Jul 12 | 2 wks  | **M1** Cell provisions         | `make infra-up` runs 7 containers; AC-T1–T6 |
| 2 — Data + API core          | Jul 13 – Jul 26 | 2 wks  | **M2** Claims API live         | Claim persisted + event; AC-A1–A2           |
| 3 — API complete + metrics   | Jul 27 – Aug 9  | 2 wks  | **M3** Metrics/CCI-v0 + export | AC-A4–A6                                    |
| 4 — AI Steward Worker        | Aug 10 – Aug 23 | 2 wks  | **M4** AI Steward live         | AC-A3; provenance + human review            |
| 5 — Web UI                   | Aug 24 – Sep 6  | 2 wks  | **M5** UI complete             | Dashboard + E2E per screen                  |
| 6 — E2E, Hardening & Release | Sep 7 – Sep 13  | 1 wk   | **M6** `v0.1.0` shipped        | All AC pass; tag cut                        |

**Total: ~12 weeks · POC delivered by 2026-09-13.**

### 11.2 Critical path & dependencies

```
S0 ─▶ S1 ─▶ S2 ─┬─▶ S3 ─┐
                └─▶ S4 ─┴─▶ S5 ─▶ S6
```

- **Critical path:** S0 → S1 → S2 → S3 → S5 → S6 (the UI depends on the metrics/export API contracts from S3).
- **S3 and S4 are partially parallelizable** once S2 lands (both depend only on claims + schema). A solo developer will typically sequence S3 then S4; the dependency graph permits interleaving if capacity allows.
- **S5 (web)** consumes contracts from S3 (metrics/export) and S4 (insights), so it must follow both.
- **Slack:** Sprints 0 and 6 are one week each and act as buffers; if a 2-week sprint overruns, absorb into the following week before compressing scope (never compress the gates).

---

## 12. Risk Assessment & Mitigation

Probability (P) and Impact (I) are rated Low/Med/High. **Score = P × I** (High×High = top priority).

| ID  | Risk                                                                        | P    | I    | Score | Mitigation                                                                                                                 | Trigger / early signal                          |
| --- | --------------------------------------------------------------------------- | ---- | ---- | ----- | -------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------- |
| R1  | **Prompt injection** via untrusted claim/proof text manipulates the Steward | Med  | High | High  | Treat claim text as data, not instructions; system-prompt isolation; output advisory + human-reviewed; LLM01 tests in S4   | Injection test fails; unexpected model behavior |
| R2  | **Secret leakage** (`.env`/`*.tfvars`/state committed)                      | Med  | High | High  | gitleaks pre-commit + CI; `.gitignore`; only `*.example` tracked; rotate on incident                                       | gitleaks hit; secret in diff                    |
| R3  | **Ollama model size / hardware latency** slows or blocks the slice          | High | Med  | High  | Async queue decouples inference from API; pin small models (`llama3.2`); document disk/bandwidth needs; timeouts + retries | Long p95; model pull failures                   |
| R4  | **Solo-dev bus factor** — single point of knowledge/availability            | High | Med  | High  | Plan + ADRs + tests as living docs; AI review agents as second opinion; everything in version control                      | Work stalls; undocumented decisions             |
| R5  | **Terraform docker-provider volume/persistence quirks**                     | Med  | Med  | Med   | Terratest persistence check; explicit named volumes; AC-T4 restart test                                                    | Data lost on restart; apply drift               |
| R6  | **pgvector / embedding complexity** for duplicate detection                 | Med  | Med  | Med   | Keep duplicate-detection minimal; pgvector in primary DB at POC scale; fall back to non-vector heuristic if needed         | Slow similarity queries; setup friction         |
| R7  | **Redis queue durability / worker races**                                   | Med  | Med  | Med   | Idempotent job handling; at-least-once semantics + dedupe by job id; accept modest durability at POC                       | Duplicate insights; lost jobs                   |
| R8  | **`time_to_decision` metric data availability** (no decisions yet)          | High | Low  | Med   | Null-safe metrics (FR-26); CCI-v0 computed from available submetrics; seed sample data in test-flow                        | Metric returns null unexpectedly                |
| R9  | **Scope creep** beyond the POC vertical slice                               | Med  | Med  | Med   | Honor `ARCHITECTURE.md` exclusions; defer to roadmap P1–P3; DoD ties work to FR/AC                                         | Work not mapped to an AC/FR                     |
| R10 | **Unproven Docker→k8s mapping** assumed but not validated                   | Low  | Med  | Low   | Keep mapping design-only for POC (per spec); reuse variables as ConfigMaps/Secrets later                                   | k8s assumptions contradicted                    |
| R11 | **IaC/SCA scanner noise** stalls delivery                                   | Med  | Low  | Low   | Triage High/Critical only as blockers; baseline + documented skips with rationale                                          | Pipeline red on low-severity items              |

---

## 13. Success Metrics & Monitoring

### 13.1 Product KPIs (from `PRD.md` §8)

| Metric                                    | Success signal                                               |
| ----------------------------------------- | ------------------------------------------------------------ |
| `proof_to_claim_ratio`                    | > 0 — claims are backed by evidence                          |
| `verified_claim_coverage`                 | increasing — claims reach `verified`                         |
| `ai_insight_count`                        | > 0 — Steward produces reviewable insights                   |
| `decision_count` / `project_count`        | > 0 — coordination yields outcomes                           |
| `time_to_decision_avg_minutes`            | computable, trending down                                    |
| `coordination_capacity_index_v0` (CCI-v0) | computable from available submetrics; usable research signal |

**Qualitative demonstration success:** a fresh user clones and, in one session, runs `clone → tfvars → infra-init → infra-up → pull-models → create claims → attach proofs → AI insights → metrics → export → infra-down`.

### 13.2 Engineering KPIs

| KPI                                      | Target                | Source                           |
| ---------------------------------------- | --------------------- | -------------------------------- |
| Domain-logic test coverage               | ≥ 80% (CCI-v0 ≥ 95%)  | Vitest coverage report           |
| CI pass rate on `main`                   | 100% (always green)   | CI dashboard                     |
| Open High/Critical security findings     | 0 at each sprint exit | Semgrep/CodeQL/tfsec/ZAP (SARIF) |
| Commit-convention compliance             | 100%                  | commitlint                       |
| Acceptance-criteria pass rate            | 100% by M6            | AC-T/AC-A automated checks       |
| Lead time / deploy frequency of the Cell | Tracked (DORA-style)  | PR + release metadata            |

### 13.3 Monitoring & progress tracking

- **CI dashboards + SARIF** security reports per PR; coverage trend per merge.
- **Sprint burndown** against Section 11; weekly check of milestone status.
- **Runtime observability (minimal, per NFR-12):** `make logs-api|worker|web`; the live `/metrics` dashboard is itself the product's coordination monitor.
- **Acceptance traceability** (Section 14) reviewed at every sprint exit.

---

## 14. Acceptance-Criteria Traceability

Each criterion from `PRD.md`/`SPECIFICATION.md` is owned by a sprint and verified by an automated test before that sprint can exit.

### 14.1 Infrastructure (Terraform)

| AC    | Criterion                                                        | Sprint              | Verified by                |
| ----- | ---------------------------------------------------------------- | ------------------- | -------------------------- |
| AC-T1 | `terraform init/plan/apply/destroy` succeed                      | S1                  | IaC CI + Terratest         |
| AC-T2 | `apply` starts 7 containers with `villageos-*` names             | S1                  | Container-name assertion   |
| AC-T3 | `villageos-network` + 3 volumes created                          | S1                  | Terratest / docker inspect |
| AC-T4 | Postgres/MinIO/Ollama data persists across restart               | S1 (re-verified S6) | Restart persistence test   |
| AC-T5 | Terraform outputs web/api/minio/ollama URLs                      | S1                  | Output assertion           |
| AC-T6 | `destroy` removes containers/network; volume behavior documented | S1                  | Destroy test + docs        |

### 14.2 Application

| AC    | Criterion                                                                 | Sprint     | Verified by               |
| ----- | ------------------------------------------------------------------------- | ---------- | ------------------------- |
| AC-A1 | `/health` returns ok                                                      | S2         | Contract/integration test |
| AC-A2 | Create claim → persisted + `claim.created` event                          | S2         | Integration test          |
| AC-A3 | Worker consumes job → calls Ollama → saves insight + `ai_insight.created` | S4         | Integration + LLM tests   |
| AC-A4 | Attach proof → `proof.attached` event                                     | S3         | Integration (MinIO) test  |
| AC-A5 | `/metrics` returns proof-to-claim ratio; dashboard displays metrics       | S3 (UI S5) | Contract + Playwright E2E |
| AC-A6 | JSON and CSV export both work                                             | S3         | Integration (round-trip)  |
| AC-A7 | Services restart without losing Postgres/MinIO data                       | S6         | E2E restart test          |

---

## 15. Roadmap Beyond the POC

From `PRD.md` §9 — **out of scope for this plan**, recorded for continuity:

| Phase                      | Description                                                                                                                                              |
| -------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **P0 — Local Docker Cell** | _This POC_ — Terraform + Docker provider, full vertical slice (`v0.1.0`).                                                                                |
| **P1 — Kubernetes Cell**   | Second Terraform module `infra/terraform/k8s/`, mapping each resource per `ARCHITECTURE.md` §9.1; same variables as ConfigMaps/Secrets; on k3s/kind/k3d. |
| **P2 — Cloud (optional)**  | Terraform + a cloud provider; managed Postgres + external S3 via the same adapters.                                                                      |
| **P3 — Beyond POC**        | Deeper metrics, richer AI Steward, governance features — only when explicitly prioritized.                                                               |

The architecture is **cluster-ready by design**: stateless services (`web`/`api`/`worker`) scale horizontally; stateful services (`postgres`/`minio`) move to StatefulSets/PVCs or managed equivalents; the inference adapter lets Ollama be replaced without touching domain code.

---

## 16. Appendices

### 16.1 Glossary

- **Cell** — the smallest self-contained deployable unit of VillageOS.
- **Claim** — a structured statement (need/observation/proposal/risk/decision_request/opportunity).
- **Proof** — evidence attached to a claim; binary artifacts stored in MinIO, referenced by `uri`.
- **AI Steward** — asynchronous, human-in-the-loop assistant; assists but never decides.
- **Events ledger** — append-only `events` table; the auditable source of truth for metrics.
- **CCI-v0** — exploratory Coordination Capacity Index: `average_normalized(claim_quality, proof_coverage, decision_speed, project_progress, ai_support_coverage)`; null-safe.

### 16.2 References

- Project docs: [`README.md`](../README.md) · [`SPECIFICATION.md`](../SPECIFICATION.md) · [`PRD.md`](../PRD.md) · [`ARCHITECTURE.md`](../ARCHITECTURE.md).
- [Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/) · [Semantic Versioning 2.0.0](https://semver.org/).
- [NIST SSDF SP 800-218](https://csrc.nist.gov/projects/ssdf) · [OWASP Top 10](https://owasp.org/Top10/) · [OWASP API Security Top 10](https://owasp.org/API-Security/) · [OWASP Top 10 for LLM Applications](https://genai.owasp.org/) · [CIS Benchmarks](https://www.cisecurity.org/cis-benchmarks).
- Tooling: Terraform, tfsec, checkov, Trivy, tflint · Vitest, Supertest, Testcontainers, Playwright · Semgrep, CodeQL, OSV-Scanner, gitleaks · commitlint, Husky, release-please.

### 16.3 ADR index (to seed `docs/adr/`)

| ADR  | Decision (from `ARCHITECTURE.md`)                      |
| ---- | ------------------------------------------------------ |
| 0001 | Terraform as primary orchestrator (not Docker Compose) |
| 0002 | Local inference via Ollama behind an adapter           |
| 0003 | PostgreSQL 16 + pgvector as single canonical store     |
| 0004 | Redis as the AI job queue                              |
| 0005 | MinIO for proof artifacts                              |
| 0006 | Exclude heavyweight infrastructure at the POC stage    |

### 16.4 Pull Request template (DoD-encoded)

```md
## What & why

- Requirement(s): FR-** / NFR-** / AC-\_\_
- Summary:

## Checklist (Definition of Done)

- [ ] Tests written first and passing (unit + integration/E2E)
- [ ] Coverage gate met (≥80% domain; CCI-v0 ≥95%)
- [ ] fmt/lint clean; gitleaks clean; no secrets/state staged
- [ ] AI code review done; findings resolved
- [ ] AI security review done; High/Critical fixed
- [ ] CI green (tests + SAST + SCA + IaC scan [+ DAST])
- [ ] Conventional Commit type/scope correct
- [ ] Docs/ADR/changelog updated
```

---

_End of plan. Execute Section 10 sprint by sprint; gate every change through Section 8; verify against Section 14._
