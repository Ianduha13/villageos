#!/usr/bin/env bash
# PR4 — AC-T2 completion: exactly the 7 `villageos-*` service containers exist
# with deterministic names; the app containers (web/api/worker) are non-root,
# CIS-hardened, exposed per policy, and env-wired (DB/Redis/S3/LLM). The
# createbucket helper is NOT one of the 7. Run after apply; via make test-flow.
set -euo pipefail

PROJECT="${VILLAGEOS_PROJECT:-villageos}"
SERVICES="web api worker postgres redis minio ollama"
fail=0

ok() { echo "  ok:   $1"; }
no() {
  echo "  FAIL: $1" >&2
  fail=1
}
inspect() { docker inspect "$1" --format "$2" 2>/dev/null || true; }

echo "AC-T2 — the 7 service containers exist"
for svc in ${SERVICES}; do
  if [ -n "$(inspect "${PROJECT}-${svc}" '{{.Id}}')" ]; then ok "container ${PROJECT}-${svc} exists"; else no "container ${PROJECT}-${svc} missing"; fi
done
count="$(docker ps -a --filter "name=${PROJECT}-" --format '{{.Names}}' | grep -v -- '-createbucket$' | sort -u | grep -c .)"
if [ "${count}" = "7" ]; then ok "exactly 7 service containers (createbucket excluded)"; else no "expected 7 service containers, found ${count}"; fi

echo "PR4 — app container hardening (web/api/worker)"
for svc in web api worker; do
  c="${PROJECT}-${svc}"
  case "$(inspect "$c" '{{json .HostConfig.CapDrop}}')" in *'"ALL"'*) ok "${svc}: CapDrop=ALL" ;; *) no "${svc}: CapDrop missing ALL" ;; esac
  case "$(inspect "$c" '{{json .HostConfig.SecurityOpt}}')" in *no-new-privileges*) ok "${svc}: no-new-privileges" ;; *) no "${svc}: missing no-new-privileges" ;; esac
  case "$(inspect "$c" '{{.HostConfig.ReadonlyRootfs}}')" in true) ok "${svc}: ReadonlyRootfs" ;; *) no "${svc}: ReadonlyRootfs not true" ;; esac
  case "$(inspect "$c" '{{.Config.User}}')" in 101 | 101:* | *nginx*) ok "${svc}: non-root" ;; *) no "${svc}: not non-root" ;; esac
done

echo "PR4 — exposure (web/api on 127.0.0.1; worker none)"
for svc in web api; do
  case "$(inspect "${PROJECT}-${svc}" '{{json .HostConfig.PortBindings}}')" in
    *'0.0.0.0'*) no "${svc}: published on 0.0.0.0 (exposed beyond localhost)" ;;
    *'"127.0.0.1"'*) ok "${svc}: published on 127.0.0.1 only" ;;
    *) no "${svc}: not bound to loopback" ;;
  esac
done
case "$(inspect "${PROJECT}-worker" '{{json .HostConfig.PortBindings}}')" in null | '{}') ok "worker: no host-published ports" ;; *) no "worker: unexpected host ports" ;; esac

echo "PR4 — env wiring (api/worker)"
for svc in api worker; do
  envjson="$(inspect "${PROJECT}-${svc}" '{{json .Config.Env}}')"
  for kv in "LLM_PROVIDER=local" "LLM_BASE_URL=http://ollama:11434"; do
    case "${envjson}" in *"${kv}"*) ok "${svc}: ${kv}" ;; *) no "${svc}: missing ${kv}" ;; esac
  done
  for key in POSTGRES_HOST REDIS_URL S3_ENDPOINT; do
    case "${envjson}" in *"\"${key}="*) ok "${svc}: has ${key}" ;; *) no "${svc}: missing ${key}" ;; esac
  done
done

if [ "${fail}" -ne 0 ]; then
  echo "PR4 app-services: FAILED" >&2
  exit 1
fi
echo "PR4 app-services: PASSED"
