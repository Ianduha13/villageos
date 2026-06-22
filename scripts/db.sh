#!/usr/bin/env bash
# Open an interactive psql shell inside the villageos-postgres container.
# The Cell must be up first (`make infra-up`).
set -euo pipefail

CONTAINER="${VILLAGEOS_POSTGRES:-villageos-postgres}"
DB_USER="${POSTGRES_USER:-village}"
DB_NAME="${POSTGRES_DB:-villageos}"

if ! docker inspect "${CONTAINER}" >/dev/null 2>&1; then
  echo "error: ${CONTAINER} is not running — run 'make infra-up' first" >&2
  exit 1
fi

exec docker exec -it "${CONTAINER}" psql -U "${DB_USER}" -d "${DB_NAME}"
