# Docker provider configuration. Local-first by design (ADR-0001): the provider
# talks to the host's default Docker socket — no remote registry credentials or
# alternate daemon host is configured here. The same module is the blueprint for
# the future k8s/cloud modules (ARCHITECTURE §8), so configuration stays minimal.
provider "docker" {}
