ifeq ($(OS),Windows_NT)
SHELL := C:/Program Files/Git/usr/bin/sh.exe
else
SHELL := /bin/bash
endif
.SHELLFLAGS := -c
.PHONY: up down status headlamp-ui argocd-ui grafana-ui demo-policy-block demo-canary-rollback test-ci

CLUSTER_NAME ?= platform
APP_IMAGE ?= platform-api:1.0.0
FAILURE_IMAGE ?= platform-api:2.0.0
KIND_BIN_DIR ?=
TOOL_PATH = PATH="$(KIND_BIN_DIR):/usr/bin:/bin:$$PATH"
up:
	$(TOOL_PATH) CLUSTER_NAME=$(CLUSTER_NAME) bash scripts/up.sh

down:
	$(TOOL_PATH) CLUSTER_NAME=$(CLUSTER_NAME) bash scripts/down.sh

status:
	$(TOOL_PATH) kubectl cluster-info --context kind-$(CLUSTER_NAME)
	$(TOOL_PATH) kubectl get nodes
	$(TOOL_PATH) kubectl get applications.argoproj.io -A
	$(TOOL_PATH) kubectl get rollouts -A

headlamp-ui:
	$(TOOL_PATH) kubectl --context kind-$(CLUSTER_NAME) port-forward -n headlamp svc/headlamp 8081:80

argocd-ui:
	$(TOOL_PATH) kubectl --context kind-$(CLUSTER_NAME) port-forward -n argocd svc/argocd-server 8080:443

grafana-ui:
	$(TOOL_PATH) kubectl --context kind-$(CLUSTER_NAME) port-forward -n monitoring svc/observability-grafana 3000:80

demo-policy-block:
	$(TOOL_PATH) KUBE_CONTEXT=kind-$(CLUSTER_NAME) bash scripts/demo-policy-block.sh

demo-canary-rollback:
	$(TOOL_PATH) KUBE_CONTEXT=kind-$(CLUSTER_NAME) APP_IMAGE=$(APP_IMAGE) FAILURE_IMAGE=$(FAILURE_IMAGE) bash scripts/demo-canary-rollback.sh

test-ci:
	$(TOOL_PATH) bash scripts/test-ci.sh
