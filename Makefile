SHELL := bash
.SHELLFLAGS := -c
.PHONY: up down status demo-policy-block demo-canary-rollback test-ci

CLUSTER_NAME ?= platform
APP_IMAGE ?= platform-api:1.0.0
FAILURE_IMAGE ?= platform-api:2.0.0
KIND_BIN_DIR ?= $(shell cygpath -u "$$LOCALAPPDATA/Microsoft/WinGet/Packages/Kubernetes.kind_Microsoft.Winget.Source_8wekyb3d8bbwe" 2>/dev/null)


up:
	PATH="$(KIND_BIN_DIR):/usr/bin:/bin:$$PATH" CLUSTER_NAME=$(CLUSTER_NAME) bash scripts/up.sh

down:
	CLUSTER_NAME=$(CLUSTER_NAME) bash scripts/down.sh

status:
	kubectl cluster-info --context kind-$(CLUSTER_NAME)
	kubectl get nodes
	kubectl get applications.argoproj.io -A
	kubectl get rollouts -A

demo-policy-block:
	bash scripts/demo-policy-block.sh

demo-canary-rollback:
	APP_IMAGE=$(APP_IMAGE) FAILURE_IMAGE=$(FAILURE_IMAGE) bash scripts/demo-canary-rollback.sh

test-ci:
	bash scripts/test-ci.sh
