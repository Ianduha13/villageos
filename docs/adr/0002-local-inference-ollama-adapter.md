# ADR-0002: Local inference via Ollama, behind an adapter

- **Status:** Accepted
- **Date:** 2026-06-21
- **Context:** The POC must be local-first and cost-free, yet not lock into a single model server.
- **Decision:** Default to Ollama (`llama3.2` for chat, `nomic-embed-text` for embeddings) and
  isolate it behind an inference adapter interface (NFR-9). Domain code never imports an LLM SDK
  directly.
- **Consequences:** Local-first and private by default; the adapter keeps llama.cpp / vLLM / hosted
  OpenAI-compatible APIs as drop-in future options. Model downloads require disk/bandwidth, and
  inference latency depends on local hardware.
