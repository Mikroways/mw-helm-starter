CT_EXISTS := $(shell command -v ct 2> /dev/null)
HELM_SCHEMA_EXISTS := $(shell command -v helm-schema 2> /dev/null)

CT_VERSION := v3.15.0
HELM_SCHEMA_VERSION := 0.24.0
STARTERS := single-container multiple-containers php-fpm-nginx

# The helm-schema image runs as another user: map it to yours to write the schema.
DOCKER_USER_FLAGS ?= --user $(shell id -u):$(shell id -g)

ifeq ($(HELM_SCHEMA_EXISTS),)
HELM_SCHEMA := docker run --rm $(DOCKER_USER_FLAGS) --workdir=/data --volume $(PWD):/data ghcr.io/dadav/helm-schema:v$(HELM_SCHEMA_VERSION)
else
HELM_SCHEMA := helm-schema
endif

# Keep the same flags in schema and schema-check: --check compares byte for byte.
HELM_SCHEMA_FLAGS := --append-newline --skip-auto-generation required

.PHONY: lint unit-test schema schema-check

.create-charts: .clean
	helm create -p $(PWD)/single-container test/single
	helm create -p $(PWD)/multiple-containers test/multiple
	helm create -p $(PWD)/php-fpm-nginx test/fpm-nginx

lint: .create-charts
	@echo "--- Running ct linting ---"
ifeq ($(CT_EXISTS),)
	@echo "--- Using ct inside docker ---"
	docker run --rm --workdir=/data --volume $(PWD):/data quay.io/helmpack/chart-testing:$(CT_VERSION) ct lint --all --config ct.yaml
else
	@echo "--- 'Using ct binary ---"
	ct lint --all --config ct.yaml
endif

unit-test: .create-charts
	@echo "--- Running unit tests on the starter folders ---"
	helm unittest single-container
	helm unittest multiple-containers
	helm unittest php-fpm-nginx
	@echo "--- Running unit tests on the charts from helm create ---"
	helm unittest test/single
	helm unittest test/multiple
	helm unittest test/fpm-nginx

# Generate values.schema.json from the values.yaml of each starter.
schema:
	@for starter in $(STARTERS); do \
		echo "--- Generating the schema of $$starter ---"; \
		$(HELM_SCHEMA) $(HELM_SCHEMA_FLAGS) --chart-search-root $$starter || exit 1; \
	done

# Fail if a values.schema.json is missing or differs from its values.yaml.
schema-check:
	@for starter in $(STARTERS); do \
		echo "--- Checking the schema of $$starter ---"; \
		$(HELM_SCHEMA) $(HELM_SCHEMA_FLAGS) --check --chart-search-root $$starter || exit 1; \
	done

.clean:
	rm -fr test/
