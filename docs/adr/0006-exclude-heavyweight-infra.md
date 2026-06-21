# ADR-0006: Exclude heavyweight infrastructure at POC stage

- **Status:** Accepted
- **Date:** 2026-06-21
- **Context:** A research POC risks overengineering.
- **Decision:** Explicitly exclude Kafka, blockchain, IPFS, service mesh, Istio, Vault, ArgoCD,
  multi-region, heavy observability, and excessive microservices.
- **Consequences:** Keeps the vertical slice small and shippable; complexity is added only when
  justified. Some production concerns are deferred by design.
