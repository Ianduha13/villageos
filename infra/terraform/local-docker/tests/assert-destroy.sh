#!/usr/bin/env bash
# AC-T6 — after `terraform destroy` (`make infra-down`) the service containers,
# the bucket-init helper, and the network are gone. Volume behavior: the three
# named volumes are REMOVED by default (ADR-0010); set retain_volumes=true to
# keep them. Run AFTER destroy.
set -euo pipefail

PROJECT="${VILLAGEOS_PROJECT:-villageos}"
NETWORK="${VILLAGEOS_NETWORK:-villageos-network}"
RETAIN="${VILLAGEOS_RETAIN_VOLUMES:-false}"
fail=0

ok() { echo "  ok:   $1"; }
no() {
  echo "  FAIL: $1" >&2
  fail=1
}

echo "AC-T6 — containers + helper removed"
for svc in web api worker postgres redis minio ollama createbucket; do
  if docker inspect "${PROJECT}-${svc}" >/dev/null 2>&1; then no "${PROJECT}-${svc} still present"; else ok "${PROJECT}-${svc} removed"; fi
done

echo "AC-T6 — network removed"
if docker network inspect "${NETWORK}" >/dev/null 2>&1; then no "network ${NETWORK} still present"; else ok "network ${NETWORK} removed"; fi

echo "AC-T6 — volume behavior (default: removed; retain_volumes=${RETAIN})"
for v in postgres_data minio_data ollama_models; do
  present=false
  docker volume inspect "${v}" >/dev/null 2>&1 && present=true
  if [ "${RETAIN}" = "true" ]; then
    if [ "${present}" = "true" ]; then ok "volume ${v} retained (retain_volumes=true)"; else no "volume ${v} removed despite retain_volumes=true"; fi
  else
    if [ "${present}" = "false" ]; then ok "volume ${v} removed (default)"; else no "volume ${v} still present (expected removal)"; fi
  fi
done

if [ "${fail}" -ne 0 ]; then
  echo "AC-T6 destroy: FAILED" >&2
  exit 1
fi
echo "AC-T6 destroy: PASSED"
