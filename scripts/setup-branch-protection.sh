#!/usr/bin/env bash
# Apply branch protection on `main` for VillageOS Cell (DEVELOPMENT_PLAN.md §8.2).
# Requires the GitHub CLI authenticated with admin rights on the repo.
#
# Usage: scripts/setup-branch-protection.sh [owner/repo]
set -euo pipefail

REPO="${1:-$(gh repo view --json nameWithOwner -q .nameWithOwner)}"
echo "Applying branch protection to ${REPO}@main ..."

gh api -X PUT "repos/${REPO}/branches/main/protection" \
  --input - <<'JSON'
{
  "required_status_checks": {
    "strict": true,
    "checks": [
      { "context": "Format & Lint" },
      { "context": "Secret Scan (gitleaks)" },
      { "context": "Commit Lint" },
      { "context": "Tests & Coverage" },
      { "context": "SAST (Semgrep)" },
      { "context": "SCA (npm audit)" },
      { "context": "SCA (OSV-Scanner)" },
      { "context": "IaC (Terraform)" }
    ]
  },
  "enforce_admins": true,
  "required_pull_request_reviews": {
    "required_approving_review_count": 0,
    "require_code_owner_reviews": false
  },
  "required_linear_history": true,
  "allow_force_pushes": false,
  "allow_deletions": false,
  "restrictions": null
}
JSON

echo "Done. Verify in GitHub → Settings → Branches."
