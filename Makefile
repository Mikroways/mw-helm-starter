CT_EXISTS := $(shell command -v ct 2> /dev/null)


.PHONY: lint

.create-charts: .clean
	helm create -p $(PWD)/single-container test/single
	helm create -p $(PWD)/multiple-containers test/multiple
	helm create -p $(PWD)/php-fpm-nginx test/fpm-nginx

lint: .create-charts
	@echo "--- Running ct linting ---"
ifeq ($(CT_EXISTS),)
	@echo "--- Using ct inside docker ---"
	docker run -it --workdir=/data --volume $(PWD):/data quay.io/helmpack/chart-testing:v3.14.0 ct lint --all --config ct.yaml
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
.clean:
	rm -fr test/
