# ADR-0001: Terraform as primary orchestrator (not Docker Compose)

- **Status:** Accepted
- **Date:** 2026-06-21
- **Context:** The Cell must run locally now but evolve to Kubernetes/cloud later. Docker Compose
  would create a second, throwaway orchestration model that does not carry forward.
- **Decision:** Use Terraform with the `kreuzwerker/docker` provider (`~> 3.0`) as the single
  orchestration layer. Docker Compose is referenced only for comparison/migration notes.
- **Consequences:** One declarative model spans local Docker → k8s → cloud; resources, variables, and
  outputs carry over. Slightly more verbose locally, with a large payoff in portability and
  reproducibility.
