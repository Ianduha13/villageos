#!/usr/bin/env bash
# AC-T4 — stateful data persists across a container restart.
#
# Writes a marker to Postgres (a row) and MinIO (an object), `docker restart`s
# each container, then re-reads the marker. Ollama model persistence is
# exercised only if models are already present (run `make pull-models` first —
# R3: the models are large and pulled locally, never in CI); otherwise it is
# skipped with a notice.
#
# DISRUPTIVE: this restarts containers. Run against a live `make infra-up` stack.
set -euo pipefail

PROJECT="${VILLAGEOS_PROJECT:-villageos}"
NETWORK="${VILLAGEOS_NETWORK:-villageos-network}"
PG_USER="${POSTGRES_USER:-village}"
PG_DB="${POSTGRES_DB:-villageos}"
MINIO_USER="${MINIO_ROOT_USER:-village}"
MINIO_PASS="${MINIO_ROOT_PASSWORD:-villagepassword}"
BUCKET="${VILLAGEOS_BUCKET:-proofs}"
MC_IMAGE="${VILLAGEOS_MC_IMAGE:-minio/mc}"
MARKER="villageos-ac-t4-persist"
fail=0

ok() { echo "  ok:   $1"; }
no() {
  echo "  FAIL: $1" >&2
  fail=1
}

wait_healthy() { # <container>
  local c="$1" i=0
  sleep 2 # let `docker restart` flip the status out of the stale "healthy"
  until [ "$(docker inspect "$c" --format '{{.State.Health.Status}}' 2>/dev/null)" = "healthy" ]; do
    i=$((i + 1))
    [ "$i" -ge 30 ] && return 1
    sleep 2
  done
}

# --- Postgres ---------------------------------------------------------------
echo "AC-T4 — Postgres row survives restart"
docker exec "${PROJECT}-postgres" psql -U "${PG_USER}" -d "${PG_DB}" -tAc \
  "CREATE TABLE IF NOT EXISTS _ac_t4 (k text PRIMARY KEY); INSERT INTO _ac_t4 VALUES ('${MARKER}') ON CONFLICT DO NOTHING;" >/dev/null
docker restart "${PROJECT}-postgres" >/dev/null
wait_healthy "${PROJECT}-postgres" || no "postgres not healthy after restart"
got="$(docker exec "${PROJECT}-postgres" psql -U "${PG_USER}" -d "${PG_DB}" -tAc "SELECT k FROM _ac_t4 WHERE k='${MARKER}';" 2>/dev/null | tr -d '[:space:]')"
if [ "${got}" = "${MARKER}" ]; then ok "postgres marker persisted"; else no "postgres marker lost (got '${got}')"; fi

# --- MinIO ------------------------------------------------------------------
echo "AC-T4 — MinIO object survives restart"
mc_run() { # <mc-subcommand>; stdin is forwarded for `mc pipe`. The minio/mc
  # entrypoint is `mc`, so override it to /bin/sh to run a shell snippet.
  docker run --rm -i --entrypoint /bin/sh --network "${NETWORK}" -e HOME=/tmp "${MC_IMAGE}" -c \
    "mc alias set local http://minio:9000 '${MINIO_USER}' '${MINIO_PASS}' >/dev/null 2>&1 && $1"
}
if echo "${MARKER}" | mc_run "mc pipe local/${BUCKET}/_ac_t4_marker" >/dev/null 2>&1; then
  docker restart "${PROJECT}-minio" >/dev/null
  wait_healthy "${PROJECT}-minio" || no "minio not healthy after restart"
  got="$(mc_run "mc cat local/${BUCKET}/_ac_t4_marker" 2>/dev/null | tr -d '[:space:]')"
  if [ "${got}" = "${MARKER}" ]; then ok "minio object persisted"; else no "minio object lost (got '${got}')"; fi
else
  no "could not write the MinIO marker object"
fi

# --- Ollama (models — only if already pulled; R3) ---------------------------
echo "AC-T4 — Ollama models survive restart (if pulled)"
models_before="$(docker exec "${PROJECT}-ollama" ollama list 2>/dev/null | tail -n +2 | awk '{print $1}' | sort | grep -c . || true)"
if [ "${models_before:-0}" -ge 1 ]; then
  list_before="$(docker exec "${PROJECT}-ollama" ollama list 2>/dev/null | tail -n +2 | awk '{print $1}' | sort)"
  docker restart "${PROJECT}-ollama" >/dev/null
  wait_healthy "${PROJECT}-ollama" || no "ollama not healthy after restart"
  list_after="$(docker exec "${PROJECT}-ollama" ollama list 2>/dev/null | tail -n +2 | awk '{print $1}' | sort)"
  if [ "${list_before}" = "${list_after}" ]; then ok "ollama models persisted (${models_before})"; else no "ollama model set changed across restart"; fi
else
  echo "  skip: no models present — run 'make pull-models' first to exercise (R3: heavy, local)"
fi

if [ "${fail}" -ne 0 ]; then
  echo "AC-T4 restart-persistence: FAILED" >&2
  exit 1
fi
echo "AC-T4 restart-persistence: PASSED"
