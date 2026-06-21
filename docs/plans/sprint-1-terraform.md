# Sprint 1 — Terraform IaC (`infra/terraform/local-docker/`) — Implementation Plan

## Context

The VillageOS Cell is a local-first, cloud-optional, cluster-ready **Terraform POC** proving the
vertical slice `Claim → Proof → AI Steward → Metrics → Dashboard → Export`. **Sprint 0 / Phase 1
(Milestone M0)** is in `main` — governance and tooling only; there is no feature code yet. **Sprint 1**
is the first feature sprint: provision the entire seven-service Cell reproducibly with Terraform and
reach **Milestone M1 — "Cell provisions via Terraform."**

This document is the reviewed, executable plan for Sprint 1, produced before any code is written. A
later execution session should be able to implement Sprint 1 from this plan plus the repo's canonical
docs (`docs/DEVELOPMENT_PLAN.md`, `docs/EXECUTION_GUIDE.md`, `ARCHITECTURE.md`, `SPECIFICATION.md`,
`PRD.md`, `CLAUDE.md`, `CONTRIBUTING.md`) without reinterpreting requirements. It encodes the IaC-only
scope boundary, the PR decomposition, the design decisions and ADRs to write, the security posture, the
test-first mapping to AC-T1…AC-T6, and the residual open questions.

**Four decisions confirmed with the maintainer** (each the recommended option):

1. **Exposure:** publish `web:3000` + `api:8080` to host; bind MinIO console `9001` + Ollama `11434`
   to **`127.0.0.1` loopback**; Postgres `5432` + Redis `6379` **internal-only** (no host publish).
2. **Lock file:** **commit** `.terraform.lock.hcl` (un-ignore in `.gitignore`).
3. **Tests:** **shell / `docker inspect` assertions now**, defer Go/Terratest to a follow-up.
4. **`proofs` bucket:** **create now** via a one-shot `minio/mc` init container.

---

## 1. Goal & scope boundary

**Goal (DEVELOPMENT_PLAN §10, NFR-1/NFR-2):** provision the entire seven-service VillageOS Cell
reproducibly with Terraform and reach **Milestone M1 — "Cell provisions via Terraform."**

- **NFR-1:** Terraform SHALL be the primary provisioning mechanism; Docker Compose SHALL NOT be used
  for primary orchestration.
- **NFR-2:** `terraform init/plan/apply/destroy` SHALL succeed from `infra/terraform/local-docker/`.

**Milestone signal (exit demo, §10 / §6.1):**
`make infra-init && make infra-up` brings up all 7 `villageos-*` containers · `make pull-models`
downloads `llama3.2` + `nomic-embed-text` · `terraform output` prints the web/api/minio/ollama URLs ·
`make infra-down` tears down · Postgres/MinIO/Ollama data persists across restart · IaC scans clean.
**M1 reached.**

**Scope boundary (hard — Sprint 1 = IaC only):**

| In scope                                                                   | Out of scope (later sprints)                          |
| -------------------------------------------------------------------------- | ----------------------------------------------------- |
| Terraform module (network, 3 volumes, 7 containers + 1 bucket-init helper) | SQL schema / migrations (S2)                          |
| `Makefile` (10 targets)                                                    | API endpoints (S2–S3), metrics/CCI-v0 (S3)            |
| Script **stubs**: `pull-models.sh`, `db.sh`, `test-flow.sh`                | Worker / AI Steward logic (S4)                        |
| IaC CI job (`iac`) + scanners                                              | Web UI (S5), E2E/DAST (S6)                            |
| ADRs, docs, shell-based AC tests                                           | Real Dockerfiles/images for web/api/worker (S2/S4/S5) |

Because `web`/`api`/`worker` have no image yet, they are provisioned with a **placeholder image**
this sprint (decision §3, ADR-0007). This keeps the topology and the 7-container count real while
honoring the sprint boundary.

**Fixed constants (EXECUTION_GUIDE Appendix A — used exactly, no alternatives):** network
`villageos-network`; prefix `villageos-`; volumes `postgres_data` / `minio_data` / `ollama_models`;
ports web `3000` · api `8080` · minio `9000`/`9001` · ollama `11434` · postgres `5432` · redis `6379`;
PostgreSQL **16 + pgvector**; Redis **7**; Postgres db `villageos` / user `village` / pw `village`;
MinIO user `village` / pw `villagepassword` / bucket `proofs`; models `llama3.2` (chat) +
`nomic-embed-text` (embeddings); env `LLM_PROVIDER=local`, `LLM_BASE_URL=http://ollama:11434`;
Terraform `>= 1.7.0`, provider `kreuzwerker/docker ~> 3.0`; Node 20.

---

## 2. Task decomposition & PR breakdown

Six small, reviewable PRs. The dependency graph respects: **validate/fmt before scanners; provider
pinning before resources; network + volumes before containers; stateful services before app
services; lifecycle wiring before the end-to-end persistence/destroy tests.** Every PR ends with the
repo gate loop (§7): local hooks → `superpowers:code-reviewer` → `/security-review` → CI green, and
**important findings are fixed, not deferred**, then re-run to green.

> **Branching:** `feat/terraform-<slug>` etc.; **squash-merge only**; never commit to `main`.
> **Commit types** used: `feat`, `ci`, `build`, `test`, `docs`, `chore` · **scopes:** `terraform`,
> `infra`, `scripts`, `docs`, `repo` (and `deps`/`deps-dev` only if a tooling dependency is added —
> see §5; none expected). Multiple commits per PR are fine (squashed on merge); the lines below give
> the principal Conventional-Commit subject(s).

### PR1 — Module skeleton + provider pinning + committed lock file + IaC CI job

- **Objective:** stand up `versions.tf` / `providers.tf` and a minimal `variables.tf`; pin the
  provider with a **committed** multi-platform `.terraform.lock.hcl`; replace the commented IaC
  placeholder in `ci.yml` with a real `iac` job; wire local `tf:fmt`/`tf:lint`.
- **Files touched:** `infra/terraform/local-docker/{versions.tf,providers.tf,variables.tf}` (skeleton);
  `infra/terraform/local-docker/.terraform.lock.hcl` (committed); `.gitignore` (add
  `!.terraform.lock.hcl` exception); `.github/workflows/ci.yml` (new `iac` job); `CONTRIBUTING.md` +
  `scripts/setup-branch-protection.sh` (add `iac` to required-checks list — server-side enforcement
  still deferred, §7); `docs/adr/0008-image-and-provider-digest-pinning.md`,
  `docs/adr/0011-commit-terraform-lock-file.md`.
- **Tests entering:** `terraform fmt -check` + `terraform validate` (pass on skeleton) wired in CI and
  as the `tf:fmt`/`tf:lint` npm scripts; tflint/tfsec/checkov/trivy-config run green on the skeleton.
- **ACs:** foundation for **AC-T1** (`init`/`validate` succeed); enables the gate for all later ACs.
- **Commits:** `feat(terraform): scaffold local-docker module and pin kreuzwerker/docker` ·
  `build(terraform): commit multi-platform provider lock file` ·
  `ci(terraform): add IaC security job (validate/fmt/tflint/tfsec/checkov/trivy)` ·
  `docs(terraform): add ADR-0008 (digest pinning) and ADR-0011 (lock file)`.
- **Depends on:** none.

### PR2 — Network + named volumes + outputs + variable reconciliation

- **Objective:** create `villageos-network` and the three named volumes; declare all outputs
  (`web_url`, `api_url`, `minio_console_url`, `ollama_url`); finish `variables.tf` and reconcile the
  existing example files.
- **Files touched:** `infra/terraform/local-docker/{main.tf (network+volumes),outputs.tf,variables.tf}`;
  `infra/terraform/local-docker/terraform.tfvars.example` (add the missing port/network/bucket keys —
  §4); `.env.example` (confirm/align — already complete, see §4).
- **Tests entering:** AC-T3 assertion (`docker network inspect villageos-network`; `docker volume
inspect postgres_data minio_data ollama_models`); AC-T5 assertion (`terraform output -json` carries
  the four URLs with expected values — outputs are static `http://localhost:<port>` / loopback URLs,
  so this is fully satisfiable here).
- **ACs:** **AC-T3**, **AC-T5**.
- **Commits:** `feat(terraform): add villageos-network, named volumes and service URL outputs`.
- **Depends on:** PR1.

### PR3 — Stateful services (postgres / redis / minio / ollama) + bucket-init helper

- **Objective:** add the four stateful containers with digest-pinned images, healthchecks, CIS
  hardening (§5), volume mounts, and the confirmed exposure policy; add the one-shot
  `villageos-createbucket` (`minio/mc`) helper that creates `proofs` once MinIO is healthy.
- **Files touched:** `infra/terraform/local-docker/main.tf` (image + container resources);
  `docs/adr/0009-postgres-pgvector-image.md`, `docs/adr/0010-volume-persistence-and-destroy.md`,
  `docs/adr/0012-minio-proofs-bucket-via-mc.md`, `docs/adr/0013-container-exposure-and-cis-hardening.md`.
- **Tests entering:** image-digest presence check; per-container hardening assertions via `docker
inspect` (non-root user, `ReadonlyRootfs`, `CapDrop=[ALL]`, `SecurityOpt` contains
  `no-new-privileges`, no host-published port for postgres/redis); MinIO/Ollama published only on
  `127.0.0.1`.
- **ACs:** advances **AC-T2** (4 of 7 + helper); supports **AC-T4** (volumes mounted).
- **Commits:** `feat(terraform): add postgres/redis/minio/ollama containers with healthchecks and CIS
hardening` · `feat(terraform): create proofs bucket via minio/mc init container` ·
  `docs(terraform): add ADR-0009/0010/0012/0013`.
- **Depends on:** PR2.

### PR4 — App services (web / api / worker) with placeholder image + env wiring

- **Objective:** add the three app containers using the non-root placeholder image, full env wiring
  (DB/Redis/MinIO/LLM), `depends_on` ordering, hardening, and host publishing of `web:3000`/`api:8080`.
- **Files touched:** `infra/terraform/local-docker/main.tf` (3 containers + env);
  `docs/adr/0007-placeholder-images-for-app-services.md`.
- **Tests entering:** **AC-T2** completion — assert exactly **7** `villageos-*` service containers
  exist with deterministic names (`docker inspect`/shell); env-presence check on api/worker
  (`LLM_BASE_URL=http://ollama:11434`, `LLM_PROVIDER=local`, DB/S3/Redis vars).
- **ACs:** **AC-T2** (all 7).
- **Commits:** `feat(terraform): add web/api/worker placeholder containers with env wiring` ·
  `docs(terraform): add ADR-0007 (placeholder images)`.
- **Depends on:** PR3.

### PR5 — `Makefile` (all 10 targets) + script stubs

- **Objective:** add the root `Makefile` and the three executable script stubs.
- **Files touched:** `Makefile` (new); `scripts/pull-models.sh`, `scripts/db.sh`,
  `scripts/test-flow.sh` (stubs).
- **Make targets (all 10 — Appendix B, no orphans):**
  | Target | Wraps |
  |---|---|
  | `infra-init` | `terraform -chdir=infra/terraform/local-docker init` |
  | `infra-plan` | `terraform -chdir=infra/terraform/local-docker plan` |
  | `infra-up` | `terraform -chdir=infra/terraform/local-docker apply -auto-approve` |
  | `infra-down` | `terraform -chdir=infra/terraform/local-docker destroy -auto-approve` |
  | `pull-models` | `scripts/pull-models.sh` → `ollama pull llama3.2 && ollama pull nomic-embed-text` (exec'd inside `villageos-ollama`) |
  | `logs-api` | `docker logs -f villageos-api` |
  | `logs-worker` | `docker logs -f villageos-worker` |
  | `logs-web` | `docker logs -f villageos-web` |
  | `db` | `scripts/db.sh` → `docker exec -it villageos-postgres psql -U village -d villageos` |
  | `test-flow` | `scripts/test-flow.sh` (S1 stub: runs the AC assertion suite; the full Claim→Export flow lands S5+) |
- **Tests entering:** smoke check that `make -n <target>` resolves each target (no orphan/undefined
  target); script stubs are `shellcheck`-clean and exit 0 with a "stub" notice where logic is deferred.
- **ACs:** operationalizes **AC-T1** (lifecycle via `make`); harness for the §6 assertion suite.
- **Commits:** `feat(infra): add Makefile lifecycle targets for the Cell` ·
  `feat(scripts): add pull-models/db/test-flow stubs`.
- **Depends on:** PR4 (targets reference the real containers).

### PR6 — Restart-persistence + destroy tests + volume/run docs + sprint exit

- **Objective:** the end-to-end AC-T4/AC-T6 tests, the volume-behavior documentation AC-T6 requires,
  README run instructions, and the sprint-exit checklist run.
- **Files touched:** `infra/terraform/local-docker/tests/` (or `scripts/test-flow.sh` assertions) —
  restart-persistence + destroy assertions; `README.md` (run instructions + volume behavior);
  blocker-log/exit notes.
- **Tests entering:** **AC-T4** (write marker → `docker restart` postgres/minio/ollama → re-read
  marker; ollama-model persistence exercised locally after `make pull-models`, see §7/R3); **AC-T6**
  (`terraform destroy` → assert containers + network gone; document volume behavior).
- **ACs:** **AC-T4**, **AC-T6**; closes **AC-T1** (full `apply`→`destroy`).
- **Commits:** `test(terraform): add restart-persistence (AC-T4) and destroy (AC-T6) assertions` ·
  `docs(infra): document volume persistence and Cell run instructions`.
- **Depends on:** PR5.

**Coverage check — every Make target and every AC is assigned:** AC-T1 → PR1+PR5+PR6; AC-T2 → PR3+PR4;
AC-T3 → PR2; AC-T4 → PR6; AC-T5 → PR2; AC-T6 → PR6. All 10 Make targets → PR5. No orphans.

---

## 3. Design decisions & ADRs to write

New ADRs follow `docs/adr/0000-template.md` (Status · Date · Context · Decision · Consequences),
numbered from **0007** (existing 0001–0006). "Add a new ADR for any non-obvious choice" (CLAUDE.md).

| ADR      | Title                                     | Decision (recommended)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    | Written in                  |
| -------- | ----------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------- |
| **0007** | Placeholder images for app services       | Use **`nginxinc/nginx-unprivileged:alpine`** (digest-pinned) for `web`/`api`/`worker`; runs **non-root**, listens on `8080`, has a `wget` healthcheck, supports `read_only`+tmpfs. Each container carries a label `villageos.placeholder="true"` and a comment `# PLACEHOLDER → replaced by real image in S2 (api) / S4 (worker) / S5 (web)`.                                                                                                                                                                             | PR4                         |
| **0008** | Image & provider digest pinning           | Pin **every real upstream image** by `@sha256:` digest (not tag); record the human-readable tag in a trailing comment (mirrors the `ci.yml` Action-pinning convention). Obtain digests via `docker buildx imagetools inspect <tag>` (or `crane digest`). **Applies only to images that exist this sprint** (pgvector, redis, minio, ollama, minio/mc, the nginx-unprivileged placeholder); `web`/`api`/`worker` real images don't exist yet → pinned in S2/S4/S5. Provider pinned via the committed lock file (ADR-0011). | PR1                         |
| **0009** | Postgres image = pgvector/pgvector:pg16   | Use **`pgvector/pgvector:pg16`** (Postgres 16 with pgvector preinstalled), not stock `postgres`, so the single-canonical-store decision (ADR-0003) works without a custom build; digest-pinned like the rest.                                                                                                                                                                                                                                                                                                             | PR3                         |
| **0010** | Volume persistence & destroy behavior     | Three explicit **named volumes**; `terraform destroy` (`make infra-down`) **removes** them by default (clean teardown). **Restart preserves data** (the AC-T4 guarantee); **destroy discards it** — documented prominently. Provide an optional `retain_volumes` toggle (default `false`) for users who want data to survive destroy.                                                                                                                                                                                     | PR3 (decision) / PR6 (docs) |
| **0011** | Commit `.terraform.lock.hcl`              | **Commit** the lock file for reproducible, verifiable provider hashes (the sprint's main supply-chain artifact). Requires a `!.terraform.lock.hcl` exception in `.gitignore` (currently ignored). Generate multi-platform (`terraform providers lock -platform=linux_amd64 -platform=linux_arm64 -platform=darwin_arm64 -platform=darwin_amd64`) so Linux CI and macOS dev both verify. Note the gitleaks consideration (§5).                                                                                             | PR1                         |
| **0012** | Create `proofs` bucket via `minio/mc`     | A one-shot **`villageos-createbucket`** container (`minio/mc`, digest-pinned, `must_run=false`) runs `mc alias … && mc mb --ignore-existing proofs` after MinIO is healthy — idempotent, declarative, keeps the M1 demo self-contained within IaC.                                                                                                                                                                                                                                                                        | PR3                         |
| **0013** | Container exposure & CIS hardening policy | Publish **only** `web:3000` + `api:8080` to the host; bind MinIO console `9001` + Ollama `11434` to **`127.0.0.1`** (compliant with the threat model's "no exposure **beyond localhost**"); Postgres `5432`, Redis `6379`, MinIO API `9000` reachable **only on `villageos-network`**. Every container: non-root, `cap_drop=["ALL"]` (+ minimal documented `cap_add`), `no-new-privileges:true`, `read_only` root + tmpfs where viable, mandatory healthcheck, digest-pinned image.                                       | PR3/PR4                     |

**Decisions handled inline (no separate ADR — conventional / already covered):**

- **(g) Ordering & healthchecks:** `depends_on` gives Terraform-graph creation order (stateful before
  app; `createbucket` after MinIO); per-container **healthchecks** provide readiness; eventual
  readiness leans on `restart_policy="unless-stopped"`. Note: the `kreuzwerker/docker` provider's
  `depends_on` orders **creation**, it does not block on `healthy`; true health-gating is via each
  container's healthcheck + restart retries (a documented POC simplification, R5).
- **(h) Env & secrets delivery:** values flow `terraform.tfvars` → `variables.tf` → container `env`
  lists; only `*.example` is committed; real `terraform.tfvars` stays git-ignored. Follows the §2.3
  12-factor convention already established — no ADR needed.

---

## 4. Module layout (file-by-file) + 7-container topology

### 4.1 `infra/terraform/local-docker/` files

| File                       | Contents (prose)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| -------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `versions.tf`              | `terraform { required_version = ">= 1.7.0"; required_providers { docker = { source = "kreuzwerker/docker", version = "~> 3.0" } } }`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| `providers.tf`             | `provider "docker" {}` (default local socket). No remote registry/host config (local-first).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| `variables.tf`             | **Reconciled to the existing 8 tfvars keys + added port/network/bucket vars.** Credentials/models as variables (surfaced in tfvars.example): `project_name`, `postgres_db/user/password`, `minio_root_user/root_password`, `llm_chat_model`, `llm_embedding_model`. **Added** with fixed Appendix-A defaults + validation: `network_name="villageos-network"`, `minio_bucket="proofs"`, and ports `web_port=3000`, `api_port=8080`, `minio_api_port=9000`, `minio_console_port=9001`, `ollama_port=11434`, `postgres_port=5432`, `redis_port=6379`; plus `retain_volumes=false` (ADR-0010). Validations: ports are `number` 1–65535; `project_name` matches `^[a-z][a-z0-9-]*$`; passwords non-empty. **Image refs + digests live as `locals`** (pinned in code, not user-tunable). |
| `main.tf`                  | `locals` (image refs+digests, container-name map `villageos-*`, tmpfs mounts); `docker_network "villageos-network"`; 3 `docker_volume` (`postgres_data`/`minio_data`/`ollama_models`); `docker_image` per pinned image; 7 `docker_container` service blocks + 1 `villageos-createbucket` helper, each with deterministic name, `restart="unless-stopped"`, healthcheck, ports/exposure per ADR-0013, env, `depends_on`, and the hardening attributes per §5.                                                                                                                                                                                                                                                                                                                        |
| `outputs.tf`               | `web_url="http://localhost:${var.web_port}"`, `api_url="http://localhost:${var.api_port}"`, `minio_console_url="http://127.0.0.1:${var.minio_console_port}"`, `ollama_url="http://127.0.0.1:${var.ollama_port}"`.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| `terraform.tfvars.example` | **Extend, don't recreate.** Keep the existing 8 keys; **append** commented canonical values for the new vars (`network_name`, `minio_bucket`, the 7 port vars, `retain_volumes`) with a header note: _"Fixed Appendix-A constants — override only intentionally."_                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| `.terraform.lock.hcl`      | **Committed** (ADR-0011), multi-platform.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |

**`.env.example` reconciliation:** already complete (carries `PROJECT_NAME`, `POSTGRES_*`,
`REDIS_URL=redis://redis:6379`, `API_PORT`/`WEB_PORT`, `LLM_PROVIDER=local`,
`LLM_BASE_URL=http://ollama:11434`, `LLM_CHAT_MODEL`/`LLM_EMBEDDING_MODEL`, `MINIO_ROOT_*`,
`S3_ENDPOINT=http://minio:9000`, `S3_BUCKET=proofs`). **No new keys needed**; document that `.env`
feeds host npm tooling/apps while `terraform.tfvars` feeds the provider, and keep the two examples in
sync. Both are `*.example` (committed); real files git-ignored.

### 4.2 Topology table (7 services + bucket-init helper)

| Service  | Container                | Image (digest-pinned)                                     | Host-published                                     | In-network port(s) | Volume (mount)                           | Healthcheck                                                                                                    | depends_on              |
| -------- | ------------------------ | --------------------------------------------------------- | -------------------------------------------------- | ------------------ | ---------------------------------------- | -------------------------------------------------------------------------------------------------------------- | ----------------------- |
| web      | `villageos-web`          | `nginxinc/nginx-unprivileged:alpine` **PLACEHOLDER → S5** | `127.0.0.1:3000→8080`                              | 8080               | —                                        | `wget -q --spider localhost:8080`                                                                              | api                     |
| api      | `villageos-api`          | `nginxinc/nginx-unprivileged:alpine` **PLACEHOLDER → S2** | `127.0.0.1:8080→8080`                              | 8080               | —                                        | `wget -q --spider localhost:8080`                                                                              | postgres, redis, minio  |
| worker   | `villageos-worker`       | `nginxinc/nginx-unprivileged:alpine` **PLACEHOLDER → S4** | none                                               | 8080 (idle)        | —                                        | `wget -q --spider localhost:8080`                                                                              | redis, ollama, postgres |
| postgres | `villageos-postgres`     | `pgvector/pgvector:pg16`                                  | **none (internal-only)**                           | 5432               | `postgres_data:/var/lib/postgresql/data` | `pg_isready -U village -d villageos`                                                                           | —                       |
| redis    | `villageos-redis`        | `redis:7-alpine`                                          | **none (internal-only)**                           | 6379               | — (ephemeral queue, ADR-0004)            | `redis-cli ping`                                                                                               | —                       |
| minio    | `villageos-minio`        | `minio/minio`                                             | `127.0.0.1:9001` (console); **9000 internal-only** | 9000/9001          | `minio_data:/data`                       | HTTP liveness on `:9000/minio/health/live` (client availability verified at execution; TCP fallback if absent) | —                       |
| ollama   | `villageos-ollama`       | `ollama/ollama`                                           | `127.0.0.1:11434`                                  | 11434              | `ollama_models:/root/.ollama`            | `ollama list`                                                                                                  | —                       |
| _(init)_ | `villageos-createbucket` | `minio/mc`                                                | none                                               | —                  | —                                        | one-shot (`must_run=false`)                                                                                    | minio (healthy)         |

**Docker→k8s note (no implementation):** this layout maps 1:1 to the planned `infra/terraform/k8s/`
module (ARCHITECTURE §8) — containers→Deployments/StatefulSets, named volumes→PVCs, the Docker
network→Services, tfvars→ConfigMaps/Secrets. Keeping variables clean here pays off there; **not built
in S1.**

---

## 5. Security approach (CIS Docker + PostgreSQL), IaC scanners in CI, supply-chain

### 5.1 Per-container hardening matrix (CIS Docker)

| Container          | Non-root                                                                                                                          | `cap_drop` / `cap_add`                                                                                      | `no-new-privileges` | `read_only` + tmpfs                                                         | Digest-pinned    | Host exposure                          |
| ------------------ | --------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------- | ------------------- | --------------------------------------------------------------------------- | ---------------- | -------------------------------------- |
| web / api / worker | ✅ (nginx-unprivileged)                                                                                                           | `ALL` / none                                                                                                | ✅                  | ✅ + tmpfs `/tmp`                                                           | ✅ (placeholder) | web/api `127.0.0.1` only; worker none  |
| postgres           | ✅ (image `postgres` user)                                                                                                        | `ALL` / minimal entrypoint set (`CHOWN,SETUID,SETGID,DAC_OVERRIDE,FOWNER`) — exact set confirmed test-first | ✅                  | partial (data on volume; tmpfs `/tmp`,`/run`); document any exception (R11) | ✅               | **none**                               |
| redis              | ✅ (`redis` user)                                                                                                                 | `ALL` / none                                                                                                | ✅                  | ✅ + tmpfs                                                                  | ✅               | **none**                               |
| minio              | ⚠ root (R11) — non-root blocked by named-volume ownership; mitigated by caps/no-new-priv/read_only + internal exposure (ADR-0013) | `ALL` / none                                                                                                | ✅                  | ✅ (data on volume) + tmpfs                                                 | ✅               | `127.0.0.1:9001` only; `9000` internal |
| ollama             | ⚠ root (R11) — image uses `/root/.ollama`; mitigated as above (ADR-0013)                                                          | `ALL` / none                                                                                                | ✅                  | ✅ + tmpfs (models on volume)                                               | ✅               | `127.0.0.1:11434`                      |
| createbucket (mc)  | ⚠ root (R11) — mc image default; all caps dropped (ADR-0013)                                                                      | `ALL` / none                                                                                                | ✅                  | ✅ + tmpfs (one-shot)                                                       | ✅               | none                                   |

No container uses `privileged`. Where a control can't be applied (e.g., a cap the entrypoint truly
needs, or an image that requires root), it's a **documented, justified exception (R11)** — never a
silent drop.

### 5.2 CIS PostgreSQL footprint (S1 slice)

- **No host publish** of `5432` (and Redis `6379`) — reachable only on `villageos-network`.
- Credentials come **exclusively** from `tfvars`/`.env`; only `*.example` is committed. The example
  dev creds (`village`/`village`, `village`/`villagepassword`) are a **documented POC choice**, not a
  hardcoded default in source. (Full CIS PostgreSQL hardening — least-privilege roles, etc. — lands in
  S2.)

### 5.3 Threat-model mapping (DEVELOPMENT_PLAN §6.2)

| Asset           | Threat                        | Control in this sprint                                                                  |
| --------------- | ----------------------------- | --------------------------------------------------------------------------------------- |
| Ollama endpoint | exposure beyond localhost     | bound to `127.0.0.1` only; never published to LAN/public                                |
| MinIO           | unauthenticated/public access | creds required; console on loopback only; `proofs` bucket private (no anonymous policy) |
| Postgres/Redis  | network exposure              | no host publish; internal network only                                                  |

### 5.4 IaC scanners in CI (replace the commented placeholder)

Replace `# --- Added in Sprint 1 (IaC): ... ---` in `ci.yml` with a concrete **`iac`** job (job id
`iac`, to match the §3.9 required-checks list). Steps:

1. `terraform fmt -check -recursive`
2. `terraform -chdir=infra/terraform/local-docker init -backend=false`
3. `terraform -chdir=infra/terraform/local-docker validate`
4. `tflint --chdir=infra/terraform/local-docker`
5. `tfsec infra/terraform/local-docker`
6. `checkov -d infra/terraform/local-docker`
7. `trivy config infra/terraform/local-docker` (+ `trivy image <pinned digests>` once images are pinned)

**Policy:** **High/Critical block**; any skip needs a recorded rationale (R11). **Pinning (CI
gotchas):** install terraform + the scanners as **checksum/digest-pinned binaries** (the established
gitleaks/OSV pattern) — not unpinned marketplace actions; **any GitHub Action used is SHA-pinned**;
**do not reintroduce `npm ci`** (the `test` job keeps its `rm -f package-lock.json && npm install`).
Then add **`iac`** to the required-status-checks list in `CONTRIBUTING.md` and
`scripts/setup-branch-protection.sh` (final list: `lint`, `secret-scan`, `commitlint`, `test`, `sast`,
`sca`, `osv-scan`, **`iac`**) — noting server-side enforcement stays **deferred** (§7).

### 5.5 Supply-chain for this sprint's new artifacts

- **No `package.json`/`package-lock.json` change is expected** — scanners are OS/binary-installed and
  `tf:fmt`/`tf:lint` scripts already exist. So **`npm run scan:deps` is not triggered** this sprint.
  _If_ any tooling dependency is added to `package.json` (e.g., a JS helper), it MUST pass
  `scan:deps` (npm audit + `npm audit signatures` + OSV) and use scope `deps`/`deps-dev` per the
  commitlint config (CLAUDE.md lists `deps-dev`; CONTRIBUTING.md doesn't — verify `commitlint.config`
  and reconcile if needed).
- The sprint's real supply-chain artifacts are: the **committed provider lock file** (hashes pinned,
  multi-platform), and **every image digest** (`@sha256:`), recorded in code with the tag in a comment.
  Each is verifiable and reviewable. **gitleaks note:** after un-ignoring/committing
  `.terraform.lock.hcl`, verify gitleaks doesn't flag its `h1:`/`zh:` hash lines; if it does, add a
  **narrowly path-scoped** allowlist entry for that file with a recorded rationale — **never** broaden
  the allowlist beyond the `.secrets.baseline` hash lines (non-negotiable rule).

---

## 6. Test-first strategy mapped to AC-T1…AC-T6 + sprint-exit criteria

Tests are written **before** the resource they assert (test-first). Per the user decision, all ACs are
automated via `terraform validate` + **`docker inspect`/shell assertions** now (Terratest deferred,
§8); §14.1 explicitly accepts `docker inspect` as a verification method, so **no AC depends on the
Terratest decision.** Assertions live under the module (`tests/`) and are invoked by `make test-flow`.

| AC        | Criterion (verbatim)                                             | Concrete verification (CI-runnable)                                                                               | Lands in    |
| --------- | ---------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------- | ----------- |
| **AC-T1** | `terraform init/plan/apply/destroy` succeed                      | `iac` CI job (`init`/`validate`) + `make infra-up`/`infra-down` exit 0                                            | PR1/PR5/PR6 |
| **AC-T2** | `apply` starts 7 containers with `villageos-*` names             | `docker inspect --format '{{.Name}}'` for each of the 7 names; assert exactly 7 service containers                | PR3/PR4     |
| **AC-T3** | `villageos-network` + 3 volumes created                          | `docker network inspect villageos-network`; `docker volume inspect postgres_data minio_data ollama_models`        | PR2         |
| **AC-T4** | Postgres/MinIO/Ollama data persists across restart               | write marker (psql row / `mc cp` object / `make pull-models`), `docker restart` the three, re-read marker present | PR6         |
| **AC-T5** | Terraform outputs web/api/minio/ollama URLs                      | `terraform output -json` contains all four keys with expected values                                              | PR2         |
| **AC-T6** | `destroy` removes containers/network; volume behavior documented | post-`destroy`: assert containers + network absent; volume behavior in README/ADR-0010                            | PR6         |

**R3 / CI-weight note (no silent caps):** a full `apply` in CI is feasible for the container images,
but **pulling Ollama models (`llama3.2` ≈ GBs) is local only**. So: CI runs `iac` static analysis
always, and an **optional/gated integration job** may `apply` and assert AC-T2/T3/T5 + restart-persist
**Postgres/MinIO** (light), then `destroy`. The **Ollama-model persistence half of AC-T4** is
exercised **locally** in the M1 exit demo after `make pull-models` — this split is documented, not
hidden. Assertion scripts run identically locally and in CI.

**Sprint-exit checklist (§6.5 — verbatim, reproduced as checkboxes):**

- [ ] All mapped acceptance criteria pass as automated tests (plan §14)
- [ ] **0 open High/Critical security findings** — summed across **tfsec + checkov + trivy config +
      trivy image + `/security-review`**; **any skip has a recorded rationale (R11)**
- [ ] CI green on `main`; coverage gates met
- [ ] Milestone signal achieved (§6.1): `make infra-init && make infra-up` → 7 containers ·
      `make pull-models` → models · outputs print URLs · `make infra-down` tears down · data persists
      across restart
- [ ] Blocker log clear or each item has a tracked mitigation
- [ ] **M1 reached.**

---

## 7. Risks & mitigations

| Risk                   | Detail                                                                            | Mitigation in this plan                                                                                                                                                                                                                                                                        |
| ---------------------- | --------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **R5 (highlighted)**   | `kreuzwerker/docker` volume/persistence quirks; data loss on restart; apply drift | **Explicit named volumes**; dedicated **AC-T4 restart test**; correct mount paths (`/var/lib/postgresql/data`, `/data`, `/root/.ollama`); `terraform plan` drift check after restart; `restart_policy="unless-stopped"`; document that `depends_on` orders creation but doesn't gate on health |
| **R3**                 | Ollama model size — disk/bandwidth/latency                                        | `pull-models.sh` stub designed with a **disk/bandwidth caveat** in its header and README; models kept small (`llama3.2`); **model pull is local, not CI** (keeps CI light); `ollama_models` persistence in AC-T4 exercised only **after** a pull (documented dependency)                       |
| **R11**                | IaC/SCA scanner noise stalls delivery                                             | Triage **High/Critical only** as blockers; every skip carries a **recorded rationale**; scanners pinned for deterministic output                                                                                                                                                               |
| Provider/health-gating | `depends_on` ≠ wait-for-healthy in this provider                                  | healthchecks + restart retries for eventual readiness; documented POC simplification                                                                                                                                                                                                           |
| gitleaks vs lock file  | committed `.terraform.lock.hcl` hash lines could trip gitleaks                    | verify; if needed, **narrow path-scoped** allowlist with rationale — never broaden beyond baseline                                                                                                                                                                                             |

---

## 8. Open questions for the human

The four highest-leverage decisions were **already confirmed** with the maintainer (all recommended
options): **loopback exposure for MinIO/Ollama**, **commit the lock file**, **shell assertions now
(defer Terratest)**, **create `proofs` now via `mc`**. Remaining items — recommendations marked, safe
to proceed on the recommendation unless the maintainer objects:

| #   | Question                                                 | Recommended                                                         | Why                                                                                                                                          |
| --- | -------------------------------------------------------- | ------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | Placeholder image for web/api/worker                     | **`nginxinc/nginx-unprivileged:alpine`**                            | non-root by default → satisfies CIS hardening + `read_only`; has a `wget` healthcheck; uniform across all three; clearly labeled placeholder |
| 2   | Volume behavior on `destroy`                             | **Remove on destroy** (default), with `retain_volumes=false` toggle | matches a clean `make infra-down`; AC-T4 covers _restart_ persistence; destroy-retention available when wanted                               |
| 3   | Optional CI integration (apply→assert→destroy)           | **Gated/optional job; full demo local**                             | avoids heavy model pulls in CI (R3) while still automating light ACs                                                                         |
| 4   | `deps-dev` scope mismatch (CLAUDE.md vs CONTRIBUTING.md) | **Trust `commitlint.config`; reconcile docs**                       | only matters if a JS tooling dep is added (none expected)                                                                                    |

---

## Verification (how the execution session proves it works)

- `terraform fmt -check` + `validate` clean; `tflint`/`tfsec`/`checkov`/`trivy config` green (0
  High/Critical or recorded skips).
- `make infra-init && make infra-up` → `docker ps` shows the 7 `villageos-*` containers healthy;
  `docker network inspect villageos-network` and `docker volume inspect` the 3 volumes succeed.
- `terraform output` prints the four URLs; `web_url`/`api_url` reachable on host; MinIO console/Ollama
  reachable only on `127.0.0.1`; Postgres/Redis not host-published.
- `make pull-models` populates `ollama_models`; AC-T4 restart test passes; `make infra-down` removes
  containers + network.
- Full repo gate loop green per PR (hooks → `superpowers:code-reviewer` → `/security-review` → CI),
  important findings fixed.

---

### Confirmation

**No line of Terraform/HCL, Makefile, or script was written** while producing this plan — the artifact
is the plan itself. It respects every repo gate: PR-gated with `<type>/<scope>-<slug>` branches and
**squash-merge** (server-side branch protection acknowledged as **deferred**, sustained by discipline +
local hooks + CI status as a self-imposed contract); **Conventional Commits** (scopes
`terraform`/`infra`/`scripts`/`docs`/`repo`, `deps`/`deps-dev` only if a dep changes); the gate
sequence 1→5; supply-chain discipline applied to the lock file + image digests + pinned scanner
binaries (and `scan:deps` on any dep change); **fix important code-review/`/security-review` findings,
re-run to green**; all artifacts in **English**; and the strict **IaC-only** Sprint 1 boundary.
