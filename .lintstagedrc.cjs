module.exports = {
  // ESLint only understands JavaScript — pair it with prettier on code files.
  '*.{js,jsx,ts,tsx,cjs,mjs}': ['prettier --write', 'eslint --fix'],
  // Non-code files: format only (eslint has no config for them).
  '*.{json,md,yml,yaml}': ['prettier --write'],
  // Project policy: every dependency change triggers a supply-chain audit
  // (npm audit + registry signatures + OSV-Scanner). See CONTRIBUTING.md.
  '{package.json,package-lock.json}': () => 'npm run scan:deps',
  // Format Terraform only when the CLI is present (it lands in Sprint 1) and use
  // the same scope as the `tf:fmt` npm script so the hook and script never diverge.
  '*.tf': () =>
    "sh -c 'command -v terraform >/dev/null 2>&1 && terraform -chdir=infra/terraform/local-docker fmt -recursive || echo skip-terraform-fmt'",
};
