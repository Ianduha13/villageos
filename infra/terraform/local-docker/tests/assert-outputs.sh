#!/usr/bin/env bash
# AC-T5 — Terraform outputs the web/api/minio/ollama URLs with the expected
# host/port values (DEVELOPMENT_PLAN.md §14.1). Reads `terraform output -raw`
# so no JSON parser is required. Run after `terraform apply`; the outputs are
# static (computed from variables) so they reflect the Appendix-A constants.
set -euo pipefail

MODULE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fail=0

check_output() { # <output-name> <expected-value>
  local key="$1" expected="$2" actual
  actual="$(terraform -chdir="${MODULE_DIR}" output -raw "${key}" 2>/dev/null || echo '<missing>')"
  if [ "${actual}" = "${expected}" ]; then
    echo "  ok:   ${key} = ${actual}"
  else
    echo "  FAIL: ${key} = ${actual} (expected ${expected})" >&2
    fail=1
  fi
}

echo "AC-T5 — terraform service URL outputs"
check_output web_url "http://localhost:3000"
check_output api_url "http://localhost:8080"
check_output minio_console_url "http://127.0.0.1:9001"
check_output ollama_url "http://127.0.0.1:11434"

if [ "${fail}" -ne 0 ]; then
  echo "AC-T5: FAILED" >&2
  exit 1
fi
echo "AC-T5: PASSED"
