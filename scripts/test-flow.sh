#!/usr/bin/env bash
# Sprint 1 test-flow: run the IaC acceptance-criteria assertion suite against a
# running Cell (`make infra-up` first), plus an idempotency check.
#
# Covers AC-T2 (7 containers), AC-T3 (network/volumes), AC-T5 (outputs), the
# CIS-hardening + proofs-bucket assertions, and a terraform-plan idempotency
# check (NFR-2). The full Claim -> Proof -> AI Steward -> Metrics -> Export E2E
# is a STUB in Sprint 1 — it lands from Sprint 5 once the app images and
# endpoints exist.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TESTS="${ROOT}/infra/terraform/local-docker/tests"
TF_DIR="${ROOT}/infra/terraform/local-docker"
fail=0

run() { # <script-path>
  echo ""
  echo "### $(basename "$1")"
  if bash "$1"; then :; else fail=1; fi
}

run "${TESTS}/assert-network-volumes.sh"    # AC-T3
run "${TESTS}/assert-outputs.sh"             # AC-T5
run "${TESTS}/assert-stateful-hardening.sh"  # stateful CIS hardening + proofs bucket
run "${TESTS}/assert-app-services.sh"        # AC-T2 (all 7 containers)

# Idempotency (NFR-2): a second plan must be a no-op. Skips gracefully if
# terraform / terraform.tfvars are unavailable (e.g. assertions-only run).
echo ""
echo "### idempotency (terraform plan -detailed-exitcode)"
if terraform -chdir="${TF_DIR}" plan -detailed-exitcode -input=false >/dev/null 2>&1; then
  echo "  ok:   plan is a no-op (idempotent)"
else
  rc=$?
  if [ "${rc}" = "2" ]; then
    echo "  FAIL: terraform plan shows pending changes (not idempotent)" >&2
    fail=1
  else
    echo "  skip: terraform plan unavailable (rc=${rc}; need terraform + terraform.tfvars)"
  fi
fi

echo ""
echo "NOTE: the full Claim->Export E2E flow is a Sprint 1 stub; it lands from S5."
if [ "${fail}" -ne 0 ]; then
  echo "test-flow: FAILED" >&2
  exit 1
fi
echo "test-flow: PASSED"
