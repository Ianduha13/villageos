# tflint configuration for the local-docker module (used by `npm run tf:lint`
# and the CI `iac` job). The bundled `terraform` ruleset stays enabled.
#
# `terraform_unused_declarations` is disabled for Sprint 1: input variables
# (credentials, models, and — from PR2 — ports/network/bucket) are declared
# ahead of the container resources that consume them, which land incrementally
# in PR3/PR4. Without this, every not-yet-wired variable raises a warning during
# the sprint. Re-evaluate enabling it once the full topology is wired (S2+).
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

rule "terraform_unused_declarations" {
  enabled = false
}
