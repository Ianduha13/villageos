# VillageOS Cell — lifecycle targets (EXECUTION_GUIDE Appendix B).
#
# Terraform automatically reads infra/terraform/local-docker/terraform.tfvars;
# `make infra-init` bootstraps it from the committed example (dev POC creds) if
# it is missing, so the M1 demo is one command. Edit terraform.tfvars for real
# credentials — it is git-ignored and never committed.
#
# The logs-/db/pull-models targets assume the default project_name (villageos-*
# container names); db.sh and pull-models.sh accept VILLAGEOS_* env overrides.
TF_DIR := infra/terraform/local-docker
TFVARS := $(TF_DIR)/terraform.tfvars

.PHONY: help infra-init infra-plan infra-up infra-down pull-models logs-api logs-worker logs-web db test-flow
.DEFAULT_GOAL := help

help: ## list the available targets
	@grep -hE '^[a-z][a-z-]*:.*## ' $(MAKEFILE_LIST) | sort | awk -F':.*## ' '{printf "  %-13s %s\n", $$1, $$2}'

infra-init: ## terraform init (bootstraps terraform.tfvars from the example if absent)
	@if [ ! -f "$(TFVARS)" ]; then \
		echo "==> $(TFVARS) missing — copying from example (dev POC creds; edit for real use)"; \
		cp "$(TF_DIR)/terraform.tfvars.example" "$(TFVARS)"; \
	fi
	terraform -chdir=$(TF_DIR) init

infra-plan: ## terraform plan
	terraform -chdir=$(TF_DIR) plan

infra-up: ## terraform apply — start the seven-service Cell
	terraform -chdir=$(TF_DIR) apply -auto-approve

infra-down: ## terraform destroy — tear the Cell down (removes volumes unless retain_volumes=true)
	@retain=$$(echo 'var.retain_volumes' | terraform -chdir=$(TF_DIR) console 2>/dev/null || echo false); \
	if [ "$$retain" = "true" ]; then \
		echo "==> retain_volumes=true — detaching the named volumes from state so destroy keeps their data"; \
		for v in postgres_data minio_data ollama_models; do \
			if terraform -chdir=$(TF_DIR) state list 2>/dev/null | grep -qx "docker_volume.$$v"; then \
				terraform -chdir=$(TF_DIR) state rm "docker_volume.$$v" >/dev/null || { \
					echo "ERROR: failed to detach docker_volume.$$v from state; aborting before destroy to avoid deleting retained data" >&2; exit 1; }; \
			fi; \
		done; \
	fi
	terraform -chdir=$(TF_DIR) destroy -auto-approve

pull-models: ## download the Ollama models into villageos-ollama (heavy: ~GBs, local only)
	scripts/pull-models.sh

logs-api: ## follow the api container logs
	docker logs -f villageos-api

logs-worker: ## follow the worker container logs
	docker logs -f villageos-worker

logs-web: ## follow the web container logs
	docker logs -f villageos-web

db: ## open an interactive psql shell in villageos-postgres
	scripts/db.sh

test-flow: ## run the Sprint 1 AC assertion suite (full Claim->Export E2E lands S5+)
	scripts/test-flow.sh
