#!/usr/bin/env bash
# AC-T3 — `villageos-network` and the three named volumes exist after apply.
#
# Verifies the Docker network and the postgres_data / minio_data / ollama_models
# volumes via `docker network inspect` / `docker volume inspect`
# (DEVELOPMENT_PLAN.md §14.1 accepts `docker inspect` as a verification method).
# Run after `make infra-up` (or `terraform apply`); wired into `make test-flow`.
set -euo pipefail

NETWORK="${VILLAGEOS_NETWORK:-villageos-network}"
VOLUMES=(postgres_data minio_data ollama_models)
fail=0

check() { # <description> <command...>
  local desc="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    echo "  ok:   ${desc}"
  else
    echo "  FAIL: ${desc}" >&2
    fail=1
  fi
}

echo "AC-T3 — network + named volumes"
check "network '${NETWORK}' exists" docker network inspect "${NETWORK}"
for v in "${VOLUMES[@]}"; do
  check "volume '${v}' exists" docker volume inspect "${v}"
done

if [ "${fail}" -ne 0 ]; then
  echo "AC-T3: FAILED" >&2
  exit 1
fi
echo "AC-T3: PASSED"
