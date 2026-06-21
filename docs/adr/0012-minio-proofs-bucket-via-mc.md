# ADR-0012: Create the proofs bucket via a one-shot minio/mc container

- **Status:** Accepted
- **Date:** 2026-06-21
- **Context:** Proof artifacts are stored in MinIO (ADR-0005) under a `proofs` bucket. For the M1 demo to be self-contained within Terraform, the bucket must be created idempotently once MinIO is healthy — without a manual `mc` step.
- **Decision:** Add a one-shot **`villageos-createbucket`** container (`minio/mc`, digest-pinned, `must_run = false`) that waits for MinIO (retry loop on `mc alias set`), then runs `mc mb --ignore-existing local/${minio_bucket}`. It attaches to `villageos-network`, is hardened like the rest (cap_drop `ALL`, no-new-privileges, read-only root + tmpfs, `HOME=/tmp` so `mc` writes its config under the tmpfs), and `depends_on` the MinIO container.
- **Consequences:** The bucket is provisioned entirely within IaC — the M1 demo needs no manual step — and the operation is idempotent (safe to re-apply). The helper runs as root (the `mc` image default) but with all capabilities dropped and no-new-privileges set (documented R11 exception, ADR-0013). The bucket stays private (no anonymous access policy is applied).
