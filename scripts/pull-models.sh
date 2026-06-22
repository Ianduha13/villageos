#!/usr/bin/env bash
# Download the Ollama models into the running villageos-ollama container.
#
# CAVEAT (R3 — disk/bandwidth): the models are large — `llama3.2` is ~2 GB and
# `nomic-embed-text` ~270 MB. This needs disk space and bandwidth and can take
# several minutes. It is run LOCALLY, never in CI. The villageos-ollama
# container must be up first (`make infra-up`); the models persist in the
# `ollama_models` volume across restarts (AC-T4).
set -euo pipefail

CONTAINER="${VILLAGEOS_OLLAMA:-villageos-ollama}"
CHAT_MODEL="${LLM_CHAT_MODEL:-llama3.2}"
EMBED_MODEL="${LLM_EMBEDDING_MODEL:-nomic-embed-text}"

if ! docker inspect "${CONTAINER}" >/dev/null 2>&1; then
  echo "error: ${CONTAINER} is not running — run 'make infra-up' first" >&2
  exit 1
fi

echo "==> pulling ${CHAT_MODEL} (chat) — this may take a while"
docker exec "${CONTAINER}" ollama pull "${CHAT_MODEL}"
echo "==> pulling ${EMBED_MODEL} (embeddings)"
docker exec "${CONTAINER}" ollama pull "${EMBED_MODEL}"
echo "==> done. Models in the ollama_models volume:"
docker exec "${CONTAINER}" ollama list
