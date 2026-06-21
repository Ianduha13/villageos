# ADR-0009: PostgreSQL image — pgvector/pgvector:pg16

- **Status:** Accepted
- **Date:** 2026-06-21
- **Context:** ADR-0003 makes one PostgreSQL 16 instance the single canonical store for both relational data and embeddings (pgvector). The stock `postgres:16` image lacks the pgvector extension, which would force a custom Dockerfile/build — out of scope for the IaC-only Sprint 1.
- **Decision:** Use **`pgvector/pgvector:pg16`** (PostgreSQL 16 with pgvector preinstalled), digest-pinned (ADR-0008). The container is internal-only and CIS-hardened (ADR-0013); database credentials come exclusively from variables/`tfvars` (no source defaults).
- **Consequences:** pgvector is available without a custom build, keeping S1 IaC-only and satisfying ADR-0003 directly. The image is Debian-based and therefore carries upstream base-OS CVEs (see the image-CVE posture in ADR-0013). Moving to a slimmer/custom image is a tracked follow-up if CVE exposure must be reduced.
