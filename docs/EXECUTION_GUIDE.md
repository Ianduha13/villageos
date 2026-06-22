# VillageOS Cell — Phase 1 Execution Guide

> **Status:** Ready to execute · **Version:** 1.0 · **Created:** 2026-06-21
> **Companion to:** [`DEVELOPMENT_PLAN.md`](./DEVELOPMENT_PLAN.md) · [`../README.md`](../README.md) · [`../SPECIFICATION.md`](../SPECIFICATION.md) · [`../ARCHITECTURE.md`](../ARCHITECTURE.md) · [`../PRD.md`](../PRD.md)
> **Audience:** the single, AI-assisted developer building the Cell.

This is the **operational** companion to the strategic [`DEVELOPMENT_PLAN.md`](./DEVELOPMENT_PLAN.md).
The plan says _what_ to build and _in what order_; this guide is the hands-on manual for **standing up
the foundation** and **running the day-to-day process** that governs every later commit.

**How to use it:** read Sections 0–3 once while you build the foundation (this _is_ the plan's
**Sprint 0 — Foundation & Governance**, made concrete). Then keep Sections **4 (daily workflow)** and
**5 (pre-commit checklist)** open every working day. Sections 6–8 are for tracking and knowing when
you are done.

Every instruction here traces back to a section of `DEVELOPMENT_PLAN.md` (cross-referenced in
Appendix C). Nothing here invents new standards — it operationalizes the ones already approved.

---

## 0. Phase 1 in one screen — and the Setup-vs-Features line

**Phase 1 = the plan's Sprint 0 made operational, plus the daily operating system reused across
Sprints 1–6.** In Phase 1 you build **the machine that builds the product** — the gates, hooks, CI,
conventions, directory structure, and review process. **Phase 1 ships no feature code.** Its output
is a repository that _governs itself_: after Phase 1, no later commit can merge unless it passes the
gates automatically.

This matters because the team is **one developer plus AI assistance** (plan §4). A solo developer
cannot be their own impartial reviewer, so the _gates_ — not headcount — guarantee quality. Phase 1
is where those gates are installed.

### Setup/Preparation (this guide) vs. Feature Development (later sprints)

|                                       | What gets built                                                                                                                                                                     | Feature code?                      | Milestone |
| ------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------- | --------- |
| **Phase 1 / Sprint 0** — _this guide_ | `.gitignore`, `.env.example`, hooks (Husky/lint-staged), commitlint, gitleaks, CI skeleton, branch protection, PR template, CODEOWNERS, ADR seeds, test harness, directory skeleton | **No** — governance & tooling only | **M0**    |
| **Sprint 1**                          | Terraform `local-docker` module (7 containers, network, volumes), Makefile, scripts                                                                                                 | Yes — IaC                          | M1        |
| **Sprint 2**                          | SQL schema + `api` core (health, claims, events)                                                                                                                                    | Yes                                | M2        |
| **Sprint 3**                          | Proofs, decisions, projects, metrics + CCI-v0, export                                                                                                                               | Yes                                | M3        |
| **Sprint 4**                          | `worker` + AI Steward (Ollama via adapter), insights                                                                                                                                | Yes                                | M4        |
| **Sprint 5**                          | `web` UI (dashboard, claims, metrics, export)                                                                                                                                       | Yes                                | M5        |
| **Sprint 6**                          | Full E2E, hardening, DAST, `v0.1.0` release                                                                                                                                         | Yes                                | M6        |

> **Rule of thumb:** if you are writing a config, a hook, a CI job, a convention, or a directory
> placeholder → it is **Phase 1 setup**. If you are writing Terraform, SQL, an endpoint, a worker, or
> a UI screen → it is **feature work** and belongs to Sprint 1–6, written test-first behind the gates
> this guide installs.

---

## 1. Preparation & Initial Setup

_Grounds in: `README.md` "System Requirements", `DEVELOPMENT_PLAN.md` §5.1._

### 1.1 Prerequisites — install and verify

Install these once, then verify versions. Do not proceed until every check passes.

| Tool          | Required        | Verify command      | Expected          |
| ------------- | --------------- | ------------------- | ----------------- |
| Docker Engine | running locally | `docker version`    | server reachable  |
| Terraform     | `>= 1.7.0`      | `terraform version` | `Terraform v1.7+` |
| GNU Make      | any recent      | `make --version`    | `GNU Make 4.x`    |
| Node.js       | `20+`           | `node --version`    | `v20.x` or newer  |
| Git           | any recent      | `git --version`     | `git 2.x`         |

```bash
# One-shot verification — every line must succeed
docker version >/dev/null && echo "docker ok"
terraform version | head -1
node --version
make --version | head -1
git --version
```

> **Disk/bandwidth caveat (plan §5.1, README):** Ollama models (`llama3.2`, `nomic-embed-text`) are
> pulled in Sprint 1 and need several GB of disk + download. OS: Linux or macOS with Docker
> Desktop/Engine. None of this is needed to complete Phase 1, but provision for it now.

### 1.2 Create the repository skeleton (structure only — no feature code)

Create the canonical layout from `README.md` so every later sprint has a home. Use `.gitkeep`
placeholders; **do not** add application code yet.

```bash
mkdir -p \
  apps/web/src apps/api/src apps/worker/src \
  infra/sql infra/terraform/local-docker infra/terraform/k8s/future \
  data/exports scripts docs/adr \
  .github/workflows .husky
# Keep empty dirs tracked by git
find apps data scripts infra docs/adr -type d -empty -exec sh -c 'touch "$0/.gitkeep"' {} \;
```

### 1.3 Secrets & config bootstrap (non-negotiable — plan §6.3)

**Real secrets never enter git.** Only `*.example` files are tracked. Harden `.gitignore` first, then
add the example templates.

**`.gitignore`** (hardened — extends the existing file):

```gitignore
# --- Secrets & environment ---
.env
.env.*
!.env.example
*.tfvars
!*.tfvars.example

# --- Terraform state & cache ---
.terraform/
.terraform.lock.hcl
terraform.tfstate
terraform.tfstate.*
*.tfplan
crash.log

# --- Node / tooling ---
node_modules/
coverage/
dist/
build/
*.log
.DS_Store

# --- Test artifacts ---
playwright-report/
test-results/

# --- Exports (data) ---
data/exports/*.json
data/exports/*.csv
!data/exports/.gitkeep
```

**`.env.example`** (values from `SPECIFICATION.md` §9.4 — these are _example_ defaults, safe to
commit; rotate real ones in `.env`):

```dotenv
# Project
PROJECT_NAME=villageos

# Postgres
POSTGRES_DB=villageos
POSTGRES_USER=village
POSTGRES_PASSWORD=village

# Redis
REDIS_URL=redis://redis:6379

# Ports
API_PORT=8080
WEB_PORT=3000

# LLM / inference adapter (NFR-9)
LLM_PROVIDER=local
LLM_BASE_URL=http://ollama:11434
LLM_CHAT_MODEL=llama3.2
LLM_EMBEDDING_MODEL=nomic-embed-text

# Object storage (MinIO / S3-compatible)
MINIO_ROOT_USER=village
MINIO_ROOT_PASSWORD=villagepassword
S3_ENDPOINT=http://minio:9000
S3_BUCKET=proofs
```

**`infra/terraform/local-docker/terraform.tfvars.example`** (placeholder in Phase 1; the real
variables land with the Terraform module in Sprint 1):

```hcl
# Copy to terraform.tfvars (git-ignored) and adjust locally.
project_name      = "villageos"
postgres_db       = "villageos"
postgres_user     = "village"
postgres_password = "village"
minio_root_user   = "village"
minio_root_password = "villagepassword"
llm_chat_model      = "llama3.2"
llm_embedding_model = "nomic-embed-text"
```

Local working copies (git-ignored):

```bash
cp .env.example .env
cp infra/terraform/local-docker/terraform.tfvars.example \
   infra/terraform/local-docker/terraform.tfvars
```

> ⚠️ **Never** `git add` `.env` or `*.tfvars` or any `terraform.tfstate*`. The gitleaks pre-commit
> hook (Section 3.3/3.5) is your safety net, but discipline comes first.

### 1.4 Initialize the dev toolchain (tooling, not application code)

Create the root `package.json` that carries the quality toolchain and the npm scripts the gates call.

**`package.json`:**

```json
{
  "name": "villageos-cell",
  "version": "0.0.0",
  "private": true,
  "type": "module",
  "engines": { "node": ">=20" },
  "scripts": {
    "prepare": "husky",
    "format": "prettier --write .",
    "format:check": "prettier --check .",
    "lint": "eslint .",
    "lint:fix": "eslint . --fix",
    "test": "vitest run",
    "test:unit": "vitest run",
    "test:watch": "vitest",
    "test:coverage": "vitest run --coverage",
    "scan:secrets": "gitleaks protect --staged --redact --verbose",
    "tf:fmt": "terraform -chdir=infra/terraform/local-docker fmt -recursive",
    "tf:lint": "tflint --chdir=infra/terraform/local-docker"
  }
}
```

Install the toolchain (versions are resolved and pinned in `package-lock.json` at install time):

```bash
npm install -D \
  prettier eslint @eslint/js eslint-plugin-security \
  husky lint-staged \
  @commitlint/cli @commitlint/config-conventional \
  vitest @vitest/coverage-v8
npx husky init      # creates .husky/ and wires the prepare script
```

> Non-Node tools (`terraform`, `tflint`, `gitleaks`, `tfsec`, `checkov`, `trivy`, `semgrep`,
> `detect-secrets`) are CLIs installed via your OS package manager / their installers — see
> Appendix B for the one-liners.

---

## 2. Project Structure & Code Organization

_Grounds in: `DEVELOPMENT_PLAN.md` §5.3, `README.md` "Directory Structure"._

### 2.1 Canonical layout (and which sprint fills each part)

```text
villageos-cell/
├── apps/
│   ├── web/         # Next.js Shadcn UI / tailwind UI → filled in Sprint 5
│   ├── api/         # Fastify backend + domain     → Sprints 2–3
│   └── worker/      # AI Steward async worker      → Sprint 4
├── infra/
│   ├── sql/         # 001_init.sql schema          → Sprint 2
│   └── terraform/
│       ├── local-docker/   # the Cell module       → Sprint 1
│       └── k8s/            # future mapping (design)→ post-POC (P1)
├── data/exports/    # JSON/CSV exports land here    → Sprint 3 (runtime)
├── scripts/         # pull-models.sh, db.sh, test-flow.sh → Sprint 1+
├── docs/
│   ├── DEVELOPMENT_PLAN.md  ✓ exists
│   ├── EXECUTION_GUIDE.md   ✓ this file
│   └── adr/                 # ADR-0001…0006         → Phase 1 (§2.4)
├── .github/workflows/ci.yml # CI skeleton            → Phase 1 (§3.9)
├── .husky/                  # git hooks              → Phase 1 (§3.5)
├── Makefile                 # cell lifecycle         → Sprint 1
├── .env.example  ✓ Phase 1   ·  README.md ✓ exists
└── (other root docs) ✓ exist
```

Everything marked **Phase 1** is built now; everything else is feature work created behind the gates.

### 2.2 Naming conventions (apply from day one)

| Thing           | Convention                  | Example                                                      |
| --------------- | --------------------------- | ------------------------------------------------------------ |
| Containers      | `villageos-<service>`       | `villageos-api`, `villageos-postgres`                        |
| Branches        | `<type>/<scope>-<slug>`     | `feat/api-claims-endpoint`, `fix/infra-postgres-restart`     |
| Commit type     | Conventional Commits (§4.4) | `feat`, `fix`, `docs`, `chore`, …                            |
| Commit scope    | from the fixed list (§4.4)  | `web api worker infra terraform sql scripts docs metrics ai` |
| SQL migrations  | `NNN_name.sql`              | `001_init.sql`                                               |
| Terraform files | split by concern            | `versions.tf providers.tf variables.tf main.tf outputs.tf`   |
| ADRs            | `NNNN-title.md`             | `0001-terraform-as-primary-orchestrator.md`                  |

### 2.3 Module conventions

- **`apps/api` & `apps/worker`** — Node.js 20 + **Fastify** (schema-first; pairs with contract tests).
- **Inference adapter (NFR-9)** — the worker talks to Ollama only through an adapter interface, so
  llama.cpp / vLLM / OpenAI-compatible backends are drop-in. Domain code never imports an LLM SDK
  directly.
- **`infra/terraform/local-docker`** — one module, files split as above; provider pinned
  `kreuzwerker/docker ~> 3.0`.
- **Config via env/tfvars only** (12-factor) — no secrets in source.

### 2.4 Seed the ADRs

Create `docs/adr/` with a template and import the six decisions from `ARCHITECTURE.md`
(`DEVELOPMENT_PLAN.md` §16.3). Recording decisions now is the antidote to the solo-dev "bus factor"
risk (§12 R4).

**`docs/adr/0000-template.md`:**

```markdown
# ADR-NNNN: <title>

- **Status:** Accepted | Proposed | Superseded
- **Date:** YYYY-MM-DD
- **Context:** what forces this decision?
- **Decision:** what we chose.
- **Consequences:** trade-offs, follow-ups, what this rules out.
```

Seed these (titles from `ARCHITECTURE.md` ADR-1…6):

| File                                        | Decision                                                       |
| ------------------------------------------- | -------------------------------------------------------------- |
| `0001-terraform-as-primary-orchestrator.md` | Terraform (not Docker Compose) as the single orchestrator      |
| `0002-local-inference-ollama-adapter.md`    | Local inference via Ollama, behind an adapter                  |
| `0003-postgres-pgvector-canonical-store.md` | PostgreSQL 16 + pgvector as the single canonical store         |
| `0004-redis-ai-job-queue.md`                | Redis as the AI job queue                                      |
| `0005-minio-proof-artifacts.md`             | MinIO (S3-compatible) for proof artifacts                      |
| `0006-exclude-heavyweight-infra.md`         | Exclude heavyweight infra at POC stage (no Kafka/Vault/mesh/…) |

---

## 3. Quality & Security Toolchain

_Grounds in: `DEVELOPMENT_PLAN.md` §5.2 (toolchain), §6 (security), §7 (testing)._

This section installs every gate. Each subsection is **copy-paste ready**.

### 3.1 Toolchain map (what runs where — plan §5.2)

| Concern              | Tool(s)                                           | Stage                 |
| -------------------- | ------------------------------------------------- | --------------------- |
| Formatting           | `prettier`, `terraform fmt`                       | pre-commit            |
| Linting              | `eslint` (+ `eslint-plugin-security`), `tflint`   | pre-commit + CI       |
| Unit / integration   | **Vitest** + **Supertest** + **Testcontainers**   | pre-push + CI         |
| Contract             | JSON Schema / Zod vs `SPECIFICATION.md` §8        | CI                    |
| IaC security         | **tfsec**, **checkov**, **trivy config**          | CI (Sprint 1+)        |
| Container/image scan | **trivy image**                                   | CI                    |
| Secret scanning      | **gitleaks** (+ `detect-secrets` baseline)        | pre-commit + CI       |
| SAST                 | **Semgrep** + **CodeQL**                          | CI                    |
| SCA / dependencies   | `npm audit`, **OSV-Scanner**, Dependabot/Renovate | CI + scheduled        |
| DAST                 | **OWASP ZAP** baseline                            | CI (Sprint 5–6)       |
| SBOM                 | **Syft** → CycloneDX                              | Release               |
| Commit lint          | **commitlint**                                    | pre-commit (msg) + CI |
| E2E                  | **Playwright** + `scripts/test-flow.sh`           | Sprint 5–6 + CI       |
| Coverage             | Vitest coverage (v8), threshold-gated             | CI                    |

> **Phase 1 installs all of the above that are not feature-dependent.** IaC scanners activate when
> Terraform lands (S1); DAST/Playwright activate when there is a running app/UI (S5–6). The CI file
> in §3.9 leaves clearly marked placeholders for them.

### 3.2 Formatting & linting

**`.prettierrc.json`:**

```json
{
  "singleQuote": true,
  "semi": true,
  "printWidth": 100,
  "trailingComma": "all"
}
```

**`.prettierignore`:**

```gitignore
node_modules
coverage
dist
build
data/exports
.husky/_
```

**`eslint.config.js`** (flat config; security plugin enabled):

```js
import js from '@eslint/js';
import security from 'eslint-plugin-security';

export default [
  { ignores: ['node_modules', 'coverage', 'dist', 'build', '.husky/_'] },
  js.configs.recommended,
  security.configs.recommended,
  {
    languageOptions: { ecmaVersion: 2023, sourceType: 'module' },
  },
];
```

**`.tflint.hcl`** (used from Sprint 1, harmless to commit now):

```hcl
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}
```

Run locally: `npm run format`, `npm run lint`, `npm run tf:fmt`, `npm run tf:lint`.

### 3.3 Secret scanning (gitleaks + detect-secrets)

Establish a `detect-secrets` baseline and rely on gitleaks for blocking:

```bash
detect-secrets scan > .secrets.baseline   # commit this baseline; it catches drift
```

gitleaks needs no config to start (uses its default ruleset). It runs:

- **pre-commit:** `gitleaks protect --staged` (blocks the commit if a secret is staged),
- **CI:** `gitleaks detect` (fails the pipeline on any secret in history/diff).

**Verify it works (plant-and-catch dry run):**

```bash
echo 'aws_secret_access_key = "AKIAIOSFODNN7EXAMPLEKEYabcd1234567890XYZ"' > /tmp/leak.txt
git add -f /tmp/leak.txt 2>/dev/null; gitleaks protect --staged --verbose   # expect: FAIL
git reset /tmp/leak.txt; rm /tmp/leak.txt
```

### 3.4 Commit linting

**`.commitlintrc.json`** (Conventional Commits + the project's fixed scope list; `repo`/`release`/`deps`
included so the plan's own example commits pass):

```json
{
  "extends": ["@commitlint/config-conventional"],
  "rules": {
    "scope-enum": [
      2,
      "always",
      [
        "web",
        "api",
        "worker",
        "infra",
        "terraform",
        "sql",
        "scripts",
        "docs",
        "metrics",
        "ai",
        "repo",
        "release",
        "deps"
      ]
    ]
  }
}
```

### 3.5 Git hooks — Husky + lint-staged (Gates 1 & 2)

**`.lintstagedrc.cjs`:**

```js
module.exports = {
  '*.{js,jsx,ts,tsx,json,md,yml,yaml}': ['prettier --write', 'eslint --fix'],
  // terraform fmt targets a directory, so ignore the file list and format the module
  '*.tf': () => 'terraform fmt -recursive infra/terraform',
};
```

**`.husky/pre-commit`** — **Gate 1** (format, lint, secret scan):

```sh
npx lint-staged
gitleaks protect --staged --redact --verbose
```

**`.husky/commit-msg`** — **Gate 1** (Conventional Commit message):

```sh
npx --no-install commitlint --edit "$1"
```

**`.husky/pre-push`** — **Gate 2** (unit tests must pass before any push):

```sh
npm run test:unit
```

> Make the hooks executable if your git/OS needs it: `chmod +x .husky/pre-commit .husky/commit-msg .husky/pre-push`.

These hooks make "tests pass before push" and "no secret/bad message ever commits" a **mechanical
guarantee**, not a guideline (plan §8.2).

### 3.6 Testing harness (the pyramid — plan §7)

Install the harness now; **write the actual tests test-first inside each sprint** (§7.3). This is what
"unit + E2E from inception" means — the _capability_ exists from Phase 1; coverage grows with code.

| Layer       | Tool                                                                | Lands                                        |
| ----------- | ------------------------------------------------------------------- | -------------------------------------------- |
| Unit        | Vitest                                                              | Phase 1 harness; tests per domain fn from S2 |
| Integration | Vitest + **Testcontainers** (real pg/redis/minio)                   | S2+                                          |
| Contract    | Vitest + JSON Schema/Zod vs SPEC §8                                 | S2–S3                                        |
| IaC         | `terraform validate`, `tflint`, `tfsec`, `checkov` (opt. Terratest) | S1                                           |
| E2E         | **Playwright** + `scripts/test-flow.sh`                             | S2 smoke → S5–6 full                         |

**`vitest.config.js`** with coverage gates (≥80% domain; **≥95% for CCI-v0 math** — plan §7.4):

```js
import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    coverage: {
      provider: 'v8',
      reporter: ['text', 'lcov'],
      thresholds: {
        lines: 80,
        branches: 80,
        functions: 80,
        statements: 80,
        // CCI-v0 is the research signal — hold it to a higher bar (plan §7.4)
        'apps/api/src/metrics/cci*.{js,ts}': {
          lines: 95,
          branches: 95,
          functions: 95,
          statements: 95,
        },
      },
    },
  },
});
```

Add a trivial smoke test so the harness (and the CI `test` job) is green on an empty repo:

```js
// apps/api/src/__tests__/smoke.test.js
import { expect, test } from 'vitest';
test('harness is wired', () => {
  expect(1 + 1).toBe(2);
});
```

### 3.7 IaC & container security (active from Sprint 1)

Commands the CI runs once Terraform exists:

```bash
terraform -chdir=infra/terraform/local-docker validate
tflint  --chdir=infra/terraform/local-docker
tfsec   infra/terraform/local-docker
checkov -d infra/terraform/local-docker
trivy   config infra/terraform/local-docker
# image scanning once images are pinned:
# trivy image <image:tag>
```

Security focus (plan §6.1, Sprint 1): CIS Docker Benchmark — non-root, pinned image digests, no
privileged, healthchecks, least exposure; **Ollama and MinIO never published externally**.

### 3.8 SAST / SCA / DAST

- **SAST:** Semgrep (`semgrep scan --config=auto`) in CI; enable **CodeQL** via GitHub default setup.
- **SCA:** `npm audit --audit-level=high` in CI; add **OSV-Scanner** and enable **Dependabot/Renovate**
  for scheduled dependency PRs.
- **DAST:** OWASP ZAP baseline against the running `api` — wired in Sprint 5–6, not Phase 1.

### 3.9 CI skeleton (Gate 5) + branch protection

**`.github/workflows/ci.yml`** — Phase-1 jobs; commented placeholders mark where S1/S5–6 jobs attach:

```yaml
name: ci

on:
  pull_request:
    branches: [main]
  push:
    branches: [main]

permissions:
  contents: read

jobs:
  lint:
    name: Format & Lint
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with: { node-version: 20, cache: npm }
      - run: npm ci
      - run: npm run format:check
      - run: npm run lint

  secret-scan:
    name: Secret Scan (gitleaks)
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with: { fetch-depth: 0 }
      - uses: gitleaks/gitleaks-action@v2
        env:
          GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}

  commitlint:
    name: Commit Lint
    runs-on: ubuntu-latest
    if: github.event_name == 'pull_request'
    steps:
      - uses: actions/checkout@v4
        with: { fetch-depth: 0 }
      - uses: actions/setup-node@v4
        with: { node-version: 20, cache: npm }
      - run: npm ci
      - run: npx commitlint --from=${{ github.event.pull_request.base.sha }} --to=${{ github.sha }} --verbose

  test:
    name: Tests & Coverage
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with: { node-version: 20, cache: npm }
      - run: npm ci
      - run: npm run test:coverage

  sast:
    name: SAST (Semgrep)
    runs-on: ubuntu-latest
    container: { image: semgrep/semgrep }
    steps:
      - uses: actions/checkout@v4
      - run: semgrep scan --config=auto --error

  sca:
    name: SCA (npm audit)
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with: { node-version: 20, cache: npm }
      - run: npm ci
      - run: npm audit --audit-level=high

  # --- Added in Sprint 1 (IaC): tfsec / checkov / trivy config + terraform validate ---
  # --- Added in Sprint 5–6 (DAST): OWASP ZAP baseline against running api ---
```

**`CODEOWNERS`** (`.github/CODEOWNERS`) — replace with your GitHub handle:

```text
* @your-handle
```

**Branch protection on `main`** (set in GitHub repo settings → Branches — plan §8.2):

- [ ] Require a pull request before merging (no direct commits)
- [ ] Require status checks to pass: `lint`, `secret-scan`, `commitlint`, `test`, `sast`, `sca`
- [ ] Require linear history; require branches up to date
- [ ] No force-push; no deletions
- [ ] (recommended) squash-merge only

### 3.10 Security baseline to maintain (plan §6)

- **Standards → phase (§6.1):** NIST SSDF backbone everywhere; OWASP Top 10 (API S2–S3, Web S5);
  OWASP **API** Top 10 (S2–S4); OWASP **LLM** Top 10 (S4); CIS Docker (S1); CIS PostgreSQL (S2).
- **Secrets (§6.3):** only `*.example` tracked; gitleaks pre-commit + CI; `detect-secrets` baseline.
- **AI governance (§6.4):** every `ai_insight` records `model_provider`, `model_name`,
  `prompt_version` and carries `human_review_status ∈ {pending, accepted, rejected, edited}`. The AI
  **never decides** (FR-22) — enforced architecturally in S4 (the worker has no DB grant/code path to
  write `decisions`), verified by test. _(These are commitments the gates uphold once the relevant
  features exist; no AI code is written in Phase 1.)_

---

## 4. Daily Developer Workflow

_Grounds in: `DEVELOPMENT_PLAN.md` §8 (gates), §9 (commits), §3.2 (DoD), §4.3 (AI agents)._

Once Phase 1 is in place, **every change** — in any sprint — flows through the same loop.

### 4.1 The inner loop (test-first — plan §7.3)

1. Pick the acceptance criterion / requirement (FR-#, NFR-#, AC-#) the change satisfies.
2. **Write the test first** — it must fail.
3. Implement the minimum to make it pass (green).
4. Refactor with the test as your safety net.

### 4.2 The gate sequence as a working day (plan §8.1)

```text
git switch -c feat/<scope>-<slug>     # short-lived branch off main
   │   write failing test → implement → green   (inner loop, §4.1)
   ▼
GATE 1  git commit            → pre-commit hook: prettier/tf fmt · eslint/tflint · gitleaks · commitlint
   ▼
GATE 2  git push              → pre-push hook: UNIT TESTS MUST PASS (no green, no push)
   ▼
        gh pr create          → open the Pull Request (DoD template auto-loads)
   ▼
GATE 3  /code-review          → AI code review of the diff; resolve/dismiss-with-reason
   ▼
GATE 4  /security-review      → AI security review (OWASP/API/LLM/IaC/secrets); fix High/Critical
   ▼
GATE 5  CI (GitHub Actions)   → all checks green (required by branch protection)
   ▼
        squash-merge → main   → release-please updates CHANGELOG/tag
```

**Fail-closed:** a failure at any gate blocks every downstream gate. A red test never reaches review.

### 4.3 Branch, PR, merge

- **Branch:** `feat/api-claims-endpoint`, `fix/infra-postgres-restart`, `chore/repo-add-husky`.
- **PR template** — create `.github/PULL_REQUEST_TEMPLATE.md` (DoD-encoded, plan §16.4):

```markdown
## What & why

- Requirement(s): FR-** / NFR-** / AC-\_\_
- Summary:

## Checklist (Definition of Done)

- [ ] Tests written first and passing (unit + integration/E2E)
- [ ] Coverage gate met (>=80% domain; CCI-v0 >=95%)
- [ ] fmt/lint clean; gitleaks clean; no secrets/state staged
- [ ] AI code review done; findings resolved
- [ ] AI security review done; High/Critical fixed
- [ ] CI green (tests + SAST + SCA + IaC scan [+ DAST])
- [ ] Conventional Commit type/scope correct
- [ ] Docs/ADR/changelog updated
```

- **Merge:** squash-merge only; `main` stays linear and always green/releasable.

### 4.4 Conventional Commits (plan §9, README)

**Format:** `<type>[scope][!]: <description>` + optional body + optional footer.

- **Types:** `feat fix docs refactor perf test build ci chore revert`
- **Scopes:** `web api worker infra terraform sql scripts docs metrics ai` (+ `repo release deps`)
- **SemVer:** `fix:` → PATCH · `feat:` → MINOR · `feat!:` / `BREAKING CHANGE:` → MAJOR (POC stays in `0.y.z`).

Worked examples (one per sprint — plan §9.5):

```text
chore(repo): add commitlint, husky and pre-commit secret scanning       # Sprint 0
feat(terraform): provision villageos-network, volumes and 7 containers   # Sprint 1
feat(sql): add initial schema with persons, claims, events, ai_insights  # Sprint 2
feat(api): add POST /claims and record claim.created event               # Sprint 2
feat(metrics): compute CCI-v0 from available submetrics                  # Sprint 3
feat(worker): call Ollama via inference adapter and persist ai_insight   # Sprint 4
feat(web): add claim detail view with proofs, insights and events        # Sprint 5
test(e2e): assert full claim->proof->insight->metrics->export slice      # Sprint 6
```

Breaking change:

```text
feat(api)!: rename claim status `validated` to `verified`

BREAKING CHANGE: clients relying on the `validated` status must update to `verified`.
```

**Release automation:** add **release-please** (or semantic-release) so merged commits auto-generate
`CHANGELOG.md`, bump the version, and tag — culminating in **`v0.1.0`** at Sprint 6.

### 4.5 AI agents as the review gates (plan §4.3 — solo-dev second opinion)

The plan's "AI code-reviewer" and "AI security-review" roles are **invocable tools** in this
environment — this is how a solo developer gets the independent review a team would supply:

| Gate                         | Invoke                                                             | Checks                                                           |
| ---------------------------- | ------------------------------------------------------------------ | ---------------------------------------------------------------- |
| **Gate 3 — code review**     | `/code-review` (or dispatch the `superpowers:code-reviewer` agent) | diff vs. plan + conventions + correctness                        |
| **Gate 4 — security review** | `/security-review`                                                 | OWASP Top 10 / API Top 10 / LLM Top 10 / IaC misconfig / secrets |

Discipline skills: `superpowers:requesting-code-review` (before merge) and
`superpowers:receiving-code-review` (verify feedback, don't blind-apply). **You adjudicate**
dismissals and record the reason on the PR — preserving human-in-the-loop even for engineering calls.
Run a **deep security pass at each sprint exit** (plan §4.3, §8.1).

### 4.6 What blocks a merge (plan §8.3)

| Finding                                   | Action                                                         |
| ----------------------------------------- | -------------------------------------------------------------- |
| Any failing test                          | **Block** — fix before merge                                   |
| Coverage below threshold on touched files | **Block** — add tests                                          |
| gitleaks / secret detected                | **Block** — purge and rotate                                   |
| Semgrep/CodeQL High or Critical           | **Block** — remediate                                          |
| tfsec/checkov High or Critical            | **Block** — remediate or documented justified skip + rationale |
| SCA High/Critical with a fix available    | **Block** — upgrade                                            |
| Security-review agent High/Critical       | **Block** — fix or written risk-accept (rare)                  |
| Code-review agent correctness finding     | **Block** until resolved/dismissed-with-reason                 |
| Invalid Conventional Commit               | **Block** at commitlint                                        |

---

## 5. Pre-Commit Quality & Security Checklist

_Grounds in: `DEVELOPMENT_PLAN.md` §3.2 (Definition of Done) + §16.4 (PR template)._

Run this **before every commit/push** and confirm on **every PR**. The "Enforced by" column tells you
what catches it automatically — but treat the manual items with the same seriousness.

| #   | Check                                                                      | Enforced by                         | When        |
| --- | -------------------------------------------------------------------------- | ----------------------------------- | ----------- |
| 1   | Acceptance criterion named (FR-#/NFR-#/AC-#)                               | PR template (manual)                | PR          |
| 2   | Tests written **first**, now passing (unit + relevant integration/E2E)     | pre-push hook (Gate 2) + CI         | commit→push |
| 3   | Coverage gate met (≥80% domain; CCI-v0 ≥95%; no decrease on touched files) | Vitest thresholds in CI             | push/PR     |
| 4   | `prettier` / `terraform fmt` / `eslint` / `tflint` clean                   | pre-commit hook (Gate 1) + CI       | commit      |
| 5   | gitleaks clean; **no `.env` / `*.tfvars` / `terraform.tfstate*` staged**   | pre-commit hook + CI                | commit      |
| 6   | **AI code review** done; findings resolved/dismissed-with-reason           | `/code-review` (Gate 3, manual)     | PR          |
| 7   | **AI security review** done; High/Critical fixed (or written risk-accept)  | `/security-review` (Gate 4, manual) | PR          |
| 8   | CI green (tests + SAST + SCA + IaC scan [+ DAST])                          | GitHub Actions (Gate 5)             | PR          |
| 9   | Commit message is a valid Conventional Commit (correct type/scope)         | commit-msg hook + CI                | commit      |
| 10  | Relevant docs updated (README/ADR; changelog auto-generated)               | PR template (manual)                | PR          |

Quick local pre-flight (mirrors Gates 1–2 before you even open the PR):

```bash
npm run format:check && npm run lint && npm run test:coverage && npm run scan:secrets
```

---

## 6. Progress Tracking & Blockers

_Grounds in: `DEVELOPMENT_PLAN.md` §11 (timeline), §13 (metrics), §14 (traceability), §12 (risks)._

### 6.1 Milestones & schedule (plan §11)

| Sprint                          | Window (2026)   | Milestone               | Done signal                                 |
| ------------------------------- | --------------- | ----------------------- | ------------------------------------------- |
| 0 — Foundation (**this guide**) | Jun 22 – Jun 28 | **M0** Governance ready | Gates block bad commits/secrets             |
| 1 — Terraform IaC               | Jun 29 – Jul 12 | **M1** Cell provisions  | `make infra-up` runs 7 containers; AC-T1–T6 |
| 2 — Data + API core             | Jul 13 – Jul 26 | **M2** Claims API live  | Claim persisted + event; AC-A1–A2           |
| 3 — API + metrics               | Jul 27 – Aug 9  | **M3** CCI-v0 + export  | AC-A4–A6                                    |
| 4 — AI Steward Worker           | Aug 10 – Aug 23 | **M4** AI Steward live  | AC-A3; provenance + review                  |
| 5 — Web UI                      | Aug 24 – Sep 6  | **M5** UI complete      | Dashboard + E2E per screen                  |
| 6 — E2E, Hardening, Release     | Sep 7 – Sep 13  | **M6** `v0.1.0` shipped | All AC pass; tag cut                        |

Critical path: `S0 → S1 → S2 → S3 → S5 → S6` (S4 partly parallel to S3). Sprints 0 and 6 are 1-week
buffers — absorb overruns there; **never compress the gates** (plan §11.2).

### 6.2 Engineering KPIs to watch (plan §13.2)

| KPI                                  | Target                    | Source                           |
| ------------------------------------ | ------------------------- | -------------------------------- |
| Domain-logic coverage                | ≥ 80% (CCI-v0 ≥ 95%)      | Vitest coverage                  |
| CI pass rate on `main`               | 100% (always green)       | CI dashboard                     |
| Open High/Critical security findings | **0 at each sprint exit** | Semgrep/CodeQL/tfsec/ZAP (SARIF) |
| Commit-convention compliance         | 100%                      | commitlint                       |
| Acceptance-criteria pass rate        | 100% by M6                | AC-T/AC-A automated checks       |

### 6.3 Day-to-day tracking

- **Task list:** keep a running checklist (TodoWrite / GitHub Issues or Projects) mapped to the
  current sprint's deliverables.
- **Acceptance traceability (plan §14):** at each sprint exit, confirm its mapped AC are **green
  automated tests** — AC-T1…T6 (infra, S1), AC-A1…A7 (app, S2–S6). The sprint cannot exit otherwise.
- **Burndown:** weekly check against §6.1; flag slippage early and use the S0/S6 slack.
- **Runtime signal (once running):** `make logs-api|worker|web`; the live `/metrics` dashboard is
  itself the product's coordination monitor (plan §13.3).

### 6.4 Blockers — surface them, don't absorb them

Keep a lightweight **blocker log** (a section in your task tracker or a `BLOCKERS.md`). For each
blocker record: _what is blocked · which AC/FR · the trigger/early signal · mitigation in flight._
Tie blockers to the known risk register (plan §12):

| Watch for (early signal)                  | Risk                   | First move                                 |
| ----------------------------------------- | ---------------------- | ------------------------------------------ |
| Injection test fails / odd model behavior | R1 prompt injection    | treat claim text as data; LLM01 tests (S4) |
| gitleaks hit / secret in diff             | R2 secret leakage      | purge + rotate; verify `.gitignore`        |
| Long model pulls / high p95               | R3 Ollama latency      | async queue; pin small models; timeouts    |
| Work stalls / undocumented decision       | R4 solo-dev bus factor | write an ADR; lean on AI review            |
| Data lost on restart                      | R5 TF volume quirks    | AC-T4 restart test; named volumes          |
| Pipeline red on low-severity items        | R11 scanner noise      | triage High/Critical only; document skips  |

### 6.5 Sprint-exit checklist (every sprint)

- [ ] All mapped acceptance criteria pass as automated tests (plan §14)
- [ ] 0 open High/Critical security findings
- [ ] CI green on `main`; coverage gates met
- [ ] Milestone signal achieved (§6.1)
- [ ] Blocker log clear or each item has a tracked mitigation

---

## 7. Phase 1 → Sprints 0–6: the foundation handoff

Each Phase 1 element exists to make later work fast **and** safe. This is the payoff:

| Phase 1 element (built now)                     | What it enables in Sprints 1–6                                                    |
| ----------------------------------------------- | --------------------------------------------------------------------------------- |
| Pre-commit/pre-push hooks + CI (Gates 1–2, 5)   | Every later commit is auto-governed — tests/lint/secrets enforced without thought |
| Branch protection + PR template (DoD)           | No feature merges to `main` until the full Definition of Done is met              |
| commitlint + release-please                     | Conventional history → automated `CHANGELOG`/SemVer → clean `v0.1.0` at S6        |
| Test harness (Vitest/Testcontainers/Playwright) | The test-first inner loop works from the first endpoint; coverage grows with code |
| gitleaks + `.gitignore` + `.env.example`        | Secrets stay out of git across all sprints                                        |
| Security toolchain (Semgrep/tfsec/ZAP/…)        | Secure-by-default per feature; "0 High/Critical at exit" is checkable             |
| Directory skeleton + naming conventions         | `apps/`, `infra/`, `scripts/` have a home; structure never improvised             |
| ADR template + ADR-0001…0006                    | Decisions recorded → mitigates solo-dev bus factor (R4)                           |
| `/code-review` + `/security-review` gates       | The independent second opinion a solo dev otherwise lacks                         |

**Reminder of the boundary:** none of the above is a product feature. Terraform, schema, API, worker,
and UI are written **later**, test-first, _behind_ these gates. Phase 1 builds the assembly line;
Sprints 1–6 build the car.

---

## 8. Phase 1 Definition of Done (= Milestone M0)

Phase 1 is complete — and Sprint 1 (Terraform) may begin — when **all** hold (plan §10 Sprint 0 exit + §8):

- [ ] Repo skeleton + hardened `.gitignore` + `.env.example` + `terraform.tfvars.example` in place
- [ ] Husky hooks active: a **bad commit message is rejected** by commitlint
- [ ] A **planted secret is blocked** by gitleaks (pre-commit and CI)
- [ ] `package.json` toolchain installed; `npm run format:check && npm run lint && npm run test:coverage` pass
- [ ] CI workflow runs green on a trivial change; branch protection requires all checks
- [ ] **A trivial PR cannot merge unless hooks + CI are green**
- [ ] PR template, `CODEOWNERS`, ADR template + ADR-0001…0006, `CONTRIBUTING.md` (gates summary) committed
- [ ] release-please (or equivalent) wired to consume Conventional Commits

When these are true, the repository governs itself. **M0 reached.**

---

## Appendix A — Consolidated constants

_Source: `README.md`, `SPECIFICATION.md`. Use these exact values in `.env`, tfvars, and Terraform._

| Aspect        | Value                                                                                           |
| ------------- | ----------------------------------------------------------------------------------------------- |
| Terraform     | `>= 1.7.0` · provider `kreuzwerker/docker ~> 3.0`                                               |
| Node.js       | `20+` · PostgreSQL `16` + pgvector · Redis `7`                                                  |
| Ollama models | `llama3.2` (chat) · `nomic-embed-text` (embeddings)                                             |
| Network       | `villageos-network` · container prefix `villageos-`                                             |
| Volumes       | `postgres_data` · `minio_data` · `ollama_models`                                                |
| Ports         | web `3000` · api `8080` · minio `9000`/`9001` · ollama `11434` · postgres `5432` · redis `6379` |
| Postgres      | db `villageos` · user `village` · password `village`                                            |
| MinIO         | user `village` · password `villagepassword` · bucket `proofs`                                   |
| LLM env       | `LLM_PROVIDER=local` · `LLM_BASE_URL=http://ollama:11434`                                       |

## Appendix B — Quick command reference

**Make targets** (created in Sprint 1 — `README.md`):

```text
make infra-init   make infra-plan   make infra-up   make infra-down
make pull-models  make logs-api     make logs-worker  make logs-web
make db           make test-flow
```

**npm scripts** (Phase 1): `format` · `format:check` · `lint` · `lint:fix` · `test` · `test:unit` ·
`test:coverage` · `test:watch` · `scan:secrets` · `tf:fmt` · `tf:lint`

**Security/IaC CLIs** (install via OS package manager / official installers):

```bash
# examples — adjust to your platform
brew install gitleaks tflint tfsec trivy semgrep        # macOS (Homebrew)
pipx install checkov detect-secrets                     # Python tools
go install github.com/aquasecurity/tfsec/cmd/tfsec@latest   # alt for tfsec
```

## Appendix C — Cross-reference map (guide → plan)

| This guide                      | `DEVELOPMENT_PLAN.md`                                                       |
| ------------------------------- | --------------------------------------------------------------------------- |
| §0 Setup-vs-Features            | §1.2, §10, §15                                                              |
| §1 Preparation & Setup          | §5.1; README System Requirements                                            |
| §2 Structure & Organization     | §5.3; README Directory Structure; §16.3 ADRs                                |
| §3 Quality & Security Toolchain | §5.2, §6, §7                                                                |
| §4 Daily Workflow               | §8 (gates), §9 (commits), §3.2 (DoD), §4.3 (AI agents), §16.4 (PR template) |
| §5 Pre-Commit Checklist         | §3.2, §16.4                                                                 |
| §6 Tracking & Blockers          | §11, §12, §13, §14                                                          |
| §7 Foundation handoff           | §2, §10, §11.2                                                              |
| §8 Phase 1 DoD (M0)             | §10 (Sprint 0), §8                                                          |

---

_This guide operationalizes `DEVELOPMENT_PLAN.md`. Build Section 0–3 to reach **M0**, then run every
change through Section 4 and verify it against Section 5 — sprint after sprint, all the way to `v0.1.0`._
