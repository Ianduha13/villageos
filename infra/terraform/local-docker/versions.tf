# Terraform & provider version constraints for the VillageOS Cell local-docker
# module. Pinned per Appendix A: Terraform >= 1.7.0, kreuzwerker/docker ~> 3.0.
# The exact provider build is locked in the committed .terraform.lock.hcl
# (ADR-0011) so CI (Linux) and dev (macOS) verify identical provider hashes.
terraform {
  required_version = ">= 1.7.0"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}
