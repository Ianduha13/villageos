# Contributing to VillageOS Cell

This repository governs itself through automated gates. A single developer (plus AI assistance)
cannot be their own impartial reviewer, so the **gates — not headcount — guarantee quality**. Every
change, in every sprint, flows through the same loop described below.

See [`docs/EXECUTION_GUIDE.md`](./docs/EXECUTION_GUIDE.md) §4 for the full daily workflow and
[`docs/DEVELOPMENT_PLAN.md`](./docs/DEVELOPMENT_PLAN.md) §8 for the gate rationale.

## Quick start

```bash
npm install                     # installs the toolchain and wires git hooks (husky)
cp .env.example .env            # local secrets (git-ignored) — never commit .env
npm run format:check && npm run lint && npm run test:coverage   # local pre-flight
npm run scan:deps               # supply-chain audit (npm audit + signatures + OSV-Scanner)
```

Non-Node CLIs used by the gates (`gitleaks`, `detect-secrets`, `osv-scanner`, and from Sprint 1
`terraform`, `tflint`, `tfsec`, `checkov`, `trivy`, `semgrep`) are installed via your OS package
manager — see `docs/EXECUTION_GUIDE.md` Appendix B.

## The gate sequence

| Gate  | Trigger             | What runs                                                                                                                   | Enforced by                              |
| ----- | ------------------- | --------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------- |
| **1** | `git commit`        | prettier · eslint (+ `terraform fmt`/`tflint` from S1) · gitleaks · commitlint · supply-chain audit (on dependency changes) | `.husky/pre-commit`, `.husky/commit-msg` |
| **2** | `git push`          | unit tests must pass                                                                                                        | `.husky/pre-push`                        |
| **3** | Pull Request        | AI **code review** of the diff vs. plan + conventions + correctness                                                         | `superpowers:code-reviewer` agent        |
| **4** | Pull Request        | AI **security review** (OWASP / API / LLM Top 10, IaC, secrets)                                                             | `/security-review` skill                 |
| **5** | Pull Request / push | CI: lint · secret-scan · commitlint · test · SAST · SCA (npm audit + OSV-Scanner) · IaC (Terraform, from S1)                | `.github/workflows/ci.yml`               |

**Fail-closed:** a failure at any gate blocks every downstream gate. A red test never reaches review.
You adjudicate code-review dismissals and record the reason on the PR — preserving human-in-the-loop.
**Important code-review and security-review findings must be _fixed_, not merely reported or deferred** —
dismiss only genuine false-positives, each with a recorded reason.

## Branches & commits

- **Branch naming:** `<type>/<scope>-<slug>` — e.g. `feat/api-claims-endpoint`,
  `fix/infra-postgres-restart`, `chore/repo-add-husky`. Never commit directly to `main`.
- **Conventional Commits** ([1.0.0](https://www.conventionalcommits.org/en/v1.0.0/)) — enforced by
  commitlint:
  - **Types:** `feat fix docs refactor perf test build ci chore revert`
  - **Scopes:** `web api worker infra terraform sql scripts docs metrics ai repo release deps deps-dev`
  - **SemVer:** `fix:` → PATCH · `feat:` → MINOR · `feat!:` / `BREAKING CHANGE:` → MAJOR
    (the POC stays in `0.y.z` until `v0.1.0` at Sprint 6).
- **Merge:** squash-merge only; `main` stays linear and always green/releasable.
  [release-please](https://github.com/googleapis/release-please) consumes the merged Conventional
  Commits to maintain `CHANGELOG.md` and the version/tag.

## Pull requests

Open a PR with `gh pr create`; the [Definition of Done template](./.github/PULL_REQUEST_TEMPLATE.md)
loads automatically. A PR may merge only when its checklist is complete and all required CI checks
are green.

## Branch protection on `main`

Configure once in **GitHub → Settings → Branches** (or run `scripts/setup-branch-protection.sh`):

- [ ] Require a pull request before merging (no direct commits)
- [ ] Require status checks to pass: `lint`, `secret-scan`, `commitlint`, `test`, `sast`, `sca`, `osv-scan`, `iac`
- [ ] Require linear history; require branches up to date
- [ ] No force-push; no deletions
- [ ] Squash-merge only (recommended)

## Dependencies

**Every dependency change must pass a supply-chain audit — no exceptions.** Any change to
`package.json` / `package-lock.json` automatically runs `npm run scan:deps` at commit time
(`.lintstagedrc.cjs`): `npm audit` (fails on High/Critical), `npm audit signatures` (registry
signature + provenance verification), and OSV-Scanner. The same checks run in CI as the
`SCA (npm audit)` and `SCA (OSV-Scanner)` jobs, and Dependabot keeps dependencies (and SHA-pinned
Actions) current. Do not introduce or update a dependency that does not pass these checks.

## Secrets

Real secrets never enter git — only `*.example` files are tracked. The `.gitignore` blocks `.env`,
`*.tfvars`, and `terraform.tfstate*`; gitleaks (pre-commit + CI) is the safety net. A committed
`.secrets.baseline` additionally supports periodic `detect-secrets scan --baseline .secrets.baseline`
drift audits. If a secret is ever committed, **purge and rotate it**.
