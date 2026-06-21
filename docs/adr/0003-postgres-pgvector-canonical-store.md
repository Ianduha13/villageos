# ADR-0003: PostgreSQL 16 + pgvector as the single canonical store

- **Status:** Accepted
- **Date:** 2026-06-21
- **Context:** The POC needs both relational state and semantic similarity (e.g. duplicate
  detection).
- **Decision:** Use one PostgreSQL 16 instance with the pgvector extension for both relational data
  and embeddings.
- **Consequences:** "Boring technology"; avoids a separate vector database and keeps one
  backup/restore surface. Vector workloads share the primary DB — acceptable at POC scale, to be
  revisited at cluster scale.
