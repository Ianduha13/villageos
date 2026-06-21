# ADR-0005: MinIO (S3-compatible) for proof artifacts

- **Status:** Accepted
- **Date:** 2026-06-21
- **Context:** Proofs can be files (images, documents) that do not belong in a relational table.
- **Decision:** Store artifacts in MinIO (S3-compatible); proof rows reference them by `uri`.
- **Consequences:** The same code works against managed S3 in the cloud. One more service to run
  locally, trivially swappable for external S3 later.
