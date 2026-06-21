# ADR-0004: Redis as the AI job queue

- **Status:** Accepted
- **Date:** 2026-06-21
- **Context:** LLM calls are slow and must not block the API request path.
- **Decision:** Use Redis 7 as the asynchronous job queue between `api` and `worker`.
- **Consequences:** Simple, ubiquitous, and low-overhead — sufficient for POC throughput. Redis is
  in-memory, so durability guarantees are modest; acceptable for the POC and replaceable by a managed
  queue later.
