#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLUSTER_NAME="${CLUSTER_NAME:-platform}"
for tool in docker kind kubectl git openssl python curl; do
  command -v "$tool" >/dev/null || { echo "Required command not found: $tool" >&2; exit 1; }
done
docker info >/dev/null
REPO_URL="${GIT_REPO_URL:-$(git -C "$ROOT_DIR" remote get-url origin 2>/dev/null || true)}"
if [[ -z "$REPO_URL" ]]; then
  echo "Set GIT_REPO_URL or clone this repository with an origin remote before bootstrapping Argo CD." >&2
  exit 1
fi
if [[ "$REPO_URL" == git@github.com:* ]]; then
  REPO_URL="https://github.com/${REPO_URL#git@github.com:}"
elif [[ "$REPO_URL" == ssh://git@github.com/* ]]; then
  REPO_URL="https://github.com/${REPO_URL#ssh://git@github.com/}"
fi
[[ "$REPO_URL" == *.git ]] || REPO_URL="${REPO_URL}.git"
if ! kind get clusters | grep -qx "$CLUSTER_NAME"; then
  kind create cluster --name "$CLUSTER_NAME" --config "$ROOT_DIR/kind-config.yaml"
fi
if kubectl -n default get deployment argocd-server >/dev/null 2>&1; then
  echo "Found the previous Argo CD install in the default namespace. Run 'make down' and then 'make up' to recreate this local cluster." >&2
  exit 1
fi
docker build --build-arg APP_VERSION=1.0.0 -t platform-api:1.0.0 "$ROOT_DIR/app"
docker build --build-arg APP_VERSION=2.0.0 --build-arg SIMULATE_ERRORS=true -t platform-api:2.0.0 "$ROOT_DIR/app"
kind load docker-image platform-api:1.0.0 platform-api:2.0.0 --name "$CLUSTER_NAME"
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
ARGOCD_MANIFEST="$(mktemp)"
trap 'rm -f "$ARGOCD_MANIFEST" "${ROOT_APPLICATION:-$ARGOCD_MANIFEST}"' EXIT
curl --fail --silent --show-error --location \
  https://raw.githubusercontent.com/argoproj/argo-cd/v2.13.3/manifests/install.yaml \
  --output "$ARGOCD_MANIFEST"
kubectl apply -n argocd -f "$ARGOCD_MANIFEST"
kubectl -n argocd rollout status deployment/argocd-server --timeout=180s
kubectl apply -f "$ROOT_DIR/gitops/bootstrap/argocd-cm.yaml"
kubectl -n argocd rollout restart statefulset/argocd-application-controller
kubectl -n argocd rollout status statefulset/argocd-application-controller --timeout=180s
kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -
GRAFANA_PASSWORD="$(openssl rand -hex 24)"
kubectl create secret generic grafana-admin -n monitoring \
  --from-literal=admin-user=admin --from-literal=admin-password="$GRAFANA_PASSWORD" \
  --dry-run=client -o yaml | kubectl apply -f -
echo "Grafana admin password: $GRAFANA_PASSWORD"
ROOT_APPLICATION="$(mktemp)"
sed "s#https://github.com/YOUR_ORG/k8s-gitops-platform-blueprint.git#${REPO_URL}#g" \
  "$ROOT_DIR/gitops/bootstrap/root-application.yaml" > "$ROOT_APPLICATION"
kubectl apply -f "$ROOT_APPLICATION"
kubectl wait --for=jsonpath='{.status.health.status}'=Healthy \
  application/kyverno application/argo-rollouts application/observability \
  -n argocd --timeout="${BOOTSTRAP_TIMEOUT:-600s}"
kubectl wait --for=condition=Ready \
  clusterpolicy/require-explicit-image-tag clusterpolicy/require-container-resources \
  clusterpolicy/require-pod-security clusterpolicy/require-platform-labels \
  --timeout="${BOOTSTRAP_TIMEOUT:-600s}"
kubectl wait --for=jsonpath='{.status.phase}'=Healthy rollout/platform-api \
  -n demo --timeout="${BOOTSTRAP_TIMEOUT:-600s}"
echo "Argo CD platform applications and the demo rollout are healthy."
