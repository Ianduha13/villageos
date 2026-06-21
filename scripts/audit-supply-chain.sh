#!/usr/bin/env bash
# Supply-chain audit for VillageOS Cell dependencies
# (DEVELOPMENT_PLAN.md §6, EXECUTION_GUIDE.md §3.8).
#
# Runs three checks against the project's dependency tree:
#   1. npm audit            — known CVEs (fails on High/Critical)
#   2. npm audit signatures — registry signature + provenance verification
#   3. OSV-Scanner          — known vulnerabilities via the OSV database
#
# Requires: npm; osv-scanner (brew install osv-scanner).
set -euo pipefail
cd "$(dirname "$0")/.."

echo "==> [1/3] npm audit (fail on High/Critical)"
npm audit --audit-level=high

echo "==> [2/3] npm registry signatures & attestations"
npm audit signatures

echo "==> [3/3] OSV-Scanner (known vulnerabilities in the dependency tree)"
if command -v osv-scanner >/dev/null 2>&1; then
  osv-scanner scan --lockfile=package-lock.json
else
  echo "osv-scanner not installed — skipping (install: brew install osv-scanner)" >&2
fi

echo "Supply-chain audit complete."
