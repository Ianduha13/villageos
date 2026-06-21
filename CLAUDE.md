# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

**VillageOS Cell** — a local-first, cloud-optional, cluster-ready **Terraform POC** proving one vertical
slice end-to-end: **Claim → Proof → AI Steward → Metrics → Dashboard → Export**. Seven services
(`web`, `api`, `worker`, `postgres`, `redis`, `minio`, `ollama`) provisioned by Terraform on one Docker
network.

**Current state:** the **Sprint 0 / Phase 1 foundation (Milestone M0)** is in `main` — governance &
tooling only. There is **no feature code yet** (`apps/`, `infra/`, `scripts/` hold placeholders/templates
plus the supply-chain script). Feature code is added **test-first, behind the gates below**, sprint by
sprint: **S1** Terraform IaC (next) → **S2** SQL + API core → **S3** metrics/CCI-v0 + export → **S4**
worker/AI Steward → **S5** web UI → **S6** E2E + hardening + `v0.1.0`.

## Canonical docs (read the relevant one before non-trivial work)

- `CLAUDE_VILLAGEOS_CELL_TERRAFORM.md` — the originating mission/brief (thesis, scope, why Terraform); the other specs derive from it.
- `docs/DEVELOPMENT_PLAN.md` — strategy: the 7 sprints, gates, **security standards per phase**, the testing pyramid, acceptance criteria (AC-T/AC-A), risks, traceability.
- `docs/EXECUTION_GUIDE.md` — the operational manual: daily gate-driven workflow, **Appendix A (exact constants)**, **Appendix B (commands & Make targets)**, copy-paste configs.
- `CONTRIBUTING.md` — the authoritative gate sequence, Conventional Commits scopes, branch protection, and the dependency & secret policies.
- `ARCHITECTURE.md` + `docs/adr/0000-template.md` & `0001…0006` — components, topology, Docker→k8s mapping, and recorded decisions (**add a new ADR for any non-obvious choice**).
- `README.md` — system requirements, directory structure, run instructions. `SPECIFICATION.md` / `PRD.md` — FR/NFR requirements and acceptance criteria.

## Commands

```bash
npm install                       # install toolchain + wire husky hooks
npm run format:check && npm run lint && npm run test:coverage   # local pre-flight
npm run format        # prettier --write .        (check: format:check)
npm run lint          # eslint .                   (fix: lint:fix)
npm run test          # vitest run                 (watch: test:watch)
npx vitest run apps/api/src/__tests__/smoke.test.js   # a single test file
npx vitest run -t "name of the test"                  # a single test by name
npm run test:coverage # vitest run --coverage  (thresholds: 80% domain; 95% apps/api/src/metrics/cci*)
npm run scan:secrets  # gitleaks on staged changes
npm run scan:deps     # supply-chain audit: npm audit + npm audit signatures + OSV-Scanner
npm run tf:fmt / tf:lint   # Terraform (from Sprint 1; needs terraform/tflint installed)
# Sprint 1+ adds a Makefile: make infra-init|infra-plan|infra-up|infra-down|pull-models|test-flow
```

Non-Node CLIs the gates use: `gitleaks`, `detect-secrets`, `osv-scanner` (and from S1 `terraform`,
`tflint`, `tfsec`, `checkov`, `trivy`, `semgrep`). See `docs/EXECUTION_GUIDE.md` Appendix B.

## The gate sequence (the heart of this repo)

A solo dev + AI cannot self-review impartially, so **gates — not headcount — guarantee quality**, and
they are **fail-closed** (a failure blocks everything downstream):

1. **commit** → prettier · eslint · gitleaks · commitlint · supply-chain audit on dependency changes (`.husky/pre-commit`, `.husky/commit-msg`, `.lintstagedrc.cjs`)
2. **push** → unit tests (`.husky/pre-push`)
3. **PR** → **code review** via the **`superpowers:code-reviewer`** agent (use `superpowers:requesting-code-review` before requesting, `superpowers:receiving-code-review` when acting on feedback) — not a generic `/code-review`
4. **PR** → **security review** via the **`/security-review`** skill (there is no superpowers-namespaced security review; apply the same `superpowers:receiving-code-review` discipline to its findings)
5. **CI** (`.github/workflows/ci.yml`) → lint · secret-scan · commitlint · test · SAST (Semgrep) · SCA (npm audit + OSV-Scanner)

## Non-negotiable rules

- **PR-gated; never commit to `main`.** Branch `<type>/<scope>-<slug>`; **Conventional Commits** enforced by commitlint — scopes: `web api worker infra terraform sql scripts docs metrics ai repo release deps deps-dev`. **Squash-merge only.**
- **Fix important code-review / security-review (and audit) findings — do not merely report, defer, or dismiss.** Dismiss only genuine false-positives, with a recorded reason.
- **Every dependency change must pass a supply-chain audit** (`npm run scan:deps`); it runs automatically at commit time when `package*.json` changes.
- **Secrets:** only `*.example` files are tracked; real `.env`/`*.tfvars`/`terraform.tfstate*` are git-ignored; gitleaks blocks. Never weaken the `.gitleaks.toml` allowlist beyond the `.secrets.baseline` hash lines.
- **Respect the sprint boundary:** no feature code outside its sprint (IaC=S1, SQL/API=S2–S3, worker/AI=S4, web=S5).
- All new docs/comments in **English**.

## Quality & security bar (uphold in every sprint)

The bar set in Sprint 0 must hold for every feature added later — the gates exist to enforce it, and it must not be lowered to "make things pass".

- **Test-first** (failing test → minimal pass → refactor). Coverage thresholds: **≥80% domain, ≥95% for CCI-v0 math**; the harness exists from S0 and coverage grows with code. Tie each change to an acceptance criterion (FR-/NFR-/AC-).
- **Security standards by phase** (`docs/DEVELOPMENT_PLAN.md` §6): NIST SSDF throughout; OWASP Top 10 (API S2–S3, Web S5); OWASP **API** Top 10 (S2–S4); OWASP **LLM** Top 10 (S4); **CIS Docker** (S1); **CIS PostgreSQL** (S2).
- **0 open High/Critical findings at each sprint exit** (KPI). IaC scanners (tfsec/checkov/trivy) activate in S1; DAST (OWASP ZAP) in S5–S6. Run a deep `/security-review` at each sprint exit and **fix what it finds**.
- **AI governance:** every `ai_insight` records `model_provider`, `model_name`, `prompt_version` and carries `human_review_status ∈ {pending, accepted, rejected, edited}`; the **AI never decides** (FR-22) — enforced architecturally (the worker has no path to write `decisions`) and verified by test.
- **Sprint-exit checklist** (`docs/EXECUTION_GUIDE.md` §6.5): all mapped acceptance criteria pass as automated tests · 0 High/Critical · CI green & coverage met · milestone signal achieved · blocker log clear.

## CI gotchas — do NOT "fix" these back (each works around a real failure)

- **CI uses `npm install`, not `npm ci`.** The lockfile is generated on macOS and omits Linux-only native binaries (vitest's rolldown engine — npm bug #4828); `npm ci` fails on the runner. The `test` job does `rm -f package-lock.json && npm install`.
- **Secret scan runs a pinned gitleaks _binary_** (8.30.1, checksum-verified), not `gitleaks/gitleaks-action` (its bundled gitleaks ignores the `[[allowlists]]` / `regexTarget` syntax and flags the baseline).
- **OSV-Scanner & Semgrep are pinned** (binary checksum / image digest); **all GitHub Actions are SHA-pinned** (Dependabot bumps them — verify a tag exists before pinning).
- **Testing the gitleaks gate:** use a NON-example secret (e.g. a fake `ghp_…` token). gitleaks default-allowlists the canonical AWS `AKIAIOSFODNN7EXAMPLE…` key, so an "example" secret makes the gate look broken when it isn't.
- **Branch protection on `main` is deferred** (GitHub returns 403 on a private free plan). `scripts/setup-branch-protection.sh` applies it once the repo is public or on Pro/Team.

## Architecture (the parts that span files)

- **Terraform is the single orchestrator** (`kreuzwerker/docker ~> 3.0`), not Docker Compose (ADR-0001). One module `infra/terraform/local-docker/` split by concern (`versions/providers/variables/main/outputs.tf`).
- **Async AI path:** `api` persists a claim + appends to the `events` ledger + enqueues a Redis job; `worker` consumes it, calls **Ollama through an inference adapter** (NFR-9 — domain code never imports an LLM SDK directly, so the backend is swappable), persists `ai_insights`, appends an event. The **AI never decides** (FR-22): every insight is human-reviewable (`human_review_status`).
- **Event ledger:** every important mutation appends to `events`, making coordination history the source of truth for metrics (CCI-v0).
- **Single canonical store:** PostgreSQL 16 + pgvector for relational data _and_ embeddings (ADR-0003); Redis = job queue (ADR-0004); MinIO = proof artifacts (ADR-0005). **Ollama and MinIO are never exposed externally.**
- **Constants are fixed** (use exactly — `EXECUTION_GUIDE.md` Appendix A): network `villageos-network`; container prefix `villageos-`; volumes `postgres_data`/`minio_data`/`ollama_models`; ports web 3000 · api 8080 · minio 9000/9001 · ollama 11434 · postgres 5432 · redis 6379; models `llama3.2` + `nomic-embed-text`; Node 20.
