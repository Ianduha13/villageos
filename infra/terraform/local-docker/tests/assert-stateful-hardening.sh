#!/usr/bin/env bash
# PR3 — the four stateful services exist, are CIS-hardened (ADR-0013), exposed
# per policy, digest-pinned (ADR-0008), and the proofs bucket is created
# (ADR-0012). Partial AC-T2 (4 of 7) + AC-T4 prep. Run after apply; wired into
# make test-flow. Verifies via `docker inspect` (DEVELOPMENT_PLAN §14.1).
set -euo pipefail

MODULE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="${VILLAGEOS_PROJECT:-villageos}"
BUCKET="${VILLAGEOS_BUCKET:-proofs}"
fail=0

ok() { echo "  ok:   $1"; }
no() {
  echo "  FAIL: $1" >&2
  fail=1
}
inspect() { docker inspect "$1" --format "$2" 2>/dev/null || true; }

echo "PR3 — image digest pins (ADR-0008)"
for img in postgres redis minio mc ollama; do
  if grep -qE "^[[:space:]]*${img}[[:space:]]+=.*@sha256:[0-9a-f]{64}\"" "${MODULE_DIR}/main.tf"; then
    ok "image '${img}' pinned by @sha256 digest"
  else
    no "image '${img}' missing @sha256 digest pin"
  fi
done

echo "PR3 — container existence + CIS hardening"
for svc in postgres redis minio ollama; do
  c="${PROJECT}-${svc}"
  if [ -z "$(inspect "$c" '{{.Id}}')" ]; then
    no "container ${c} missing"
    continue
  fi
  ok "container ${c} exists"
  case "$(inspect "$c" '{{json .HostConfig.CapDrop}}')" in *'"ALL"'*) ok "${svc}: CapDrop=ALL" ;; *) no "${svc}: CapDrop missing ALL" ;; esac
  case "$(inspect "$c" '{{json .HostConfig.SecurityOpt}}')" in *no-new-privileges*) ok "${svc}: no-new-privileges" ;; *) no "${svc}: missing no-new-privileges" ;; esac
  case "$(inspect "$c" '{{.HostConfig.ReadonlyRootfs}}')" in true) ok "${svc}: ReadonlyRootfs" ;; *) no "${svc}: ReadonlyRootfs not true" ;; esac
done

echo "PR3 — postgres minimal cap_add; others none (R11)"
pgcaps="$(inspect "${PROJECT}-postgres" '{{json .HostConfig.CapAdd}}')"
pgnorm="${pgcaps//CAP_/}" # Docker normalizes to CAP_* — compare without the prefix
pg_ok=1
for cap in CHOWN SETGID SETUID DAC_OVERRIDE FOWNER; do
  case "${pgnorm}" in *"\"${cap}\""*) : ;; *) pg_ok=0 ;; esac
done
case "$(inspect "${PROJECT}-postgres" '{{len .HostConfig.CapAdd}}')" in 5) : ;; *) pg_ok=0 ;; esac
if [ "${pg_ok}" = "1" ]; then ok "postgres: cap_add = the 5 minimal caps only"; else no "postgres: cap_add not exactly the 5 minimal caps (${pgcaps})"; fi
for svc in redis minio ollama; do
  case "$(inspect "${PROJECT}-${svc}" '{{json .HostConfig.CapAdd}}')" in null | '[]') ok "${svc}: no cap_add" ;; *) no "${svc}: unexpected cap_add" ;; esac
done

echo "PR3 — redis runs non-root"
case "$(inspect "${PROJECT}-redis" '{{.Config.User}}')" in 999* | *redis*) ok "redis non-root user" ;; *) no "redis not running as non-root (999)" ;; esac

echo "PR3 — exposure policy (ADR-0013)"
for svc in postgres redis; do
  case "$(inspect "${PROJECT}-${svc}" '{{json .HostConfig.PortBindings}}')" in
    null | '{}') ok "${svc}: no host-published ports" ;;
    *) no "${svc}: unexpected host port publish" ;;
  esac
done
for svc in minio ollama; do
  case "$(inspect "${PROJECT}-${svc}" '{{json .HostConfig.PortBindings}}')" in
    *'0.0.0.0'*) no "${svc}: published on 0.0.0.0 (exposed beyond localhost)" ;;
    *'"127.0.0.1"'*) ok "${svc}: published on 127.0.0.1 only" ;;
    *) no "${svc}: not bound to loopback" ;;
  esac
done

echo "PR3 — proofs bucket (ADR-0012)"
bucket_ok=0
for _ in $(seq 1 15); do
  if docker exec "${PROJECT}-minio" sh -c 'ls /data 2>/dev/null' 2>/dev/null | grep -qx "${BUCKET}"; then
    bucket_ok=1
    break
  fi
  sleep 2
done
if [ "${bucket_ok}" = "1" ]; then ok "bucket '${BUCKET}' exists"; else no "bucket '${BUCKET}' not found in minio /data"; fi

if [ "${fail}" -ne 0 ]; then
  echo "PR3 stateful/hardening: FAILED" >&2
  exit 1
fi
echo "PR3 stateful/hardening: PASSED"
