#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

info() {
  printf '[smoke-test] %s\n' "$1"
}

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    printf '[smoke-test] missing required command: %s\n' "$1" >&2
    exit 1
  fi
}

require_command kubectl

info "checking Kubernetes API access"
kubectl version --client >/dev/null
kubectl cluster-info >/dev/null

info "checking required namespaces"
kubectl apply -f "$ROOT_DIR/k8s/namespaces.yaml" >/dev/null
for namespace in ingress backend auth db; do
  kubectl get namespace "$namespace" >/dev/null
done

info "checking multi-node foundation"
node_count="$(kubectl get nodes --no-headers | wc -l | tr -d ' ')"
if [ "$node_count" -lt 4 ]; then
  printf '[smoke-test] expected at least 4 nodes, found %s\n' "$node_count" >&2
  exit 1
fi

not_ready_nodes="$(kubectl get nodes --no-headers | awk '$2 != "Ready" {print $1}')"
if [ -n "$not_ready_nodes" ]; then
  printf '[smoke-test] nodes not ready:\n%s\n' "$not_ready_nodes" >&2
  exit 1
fi

info "checking cluster workloads"
kubectl get pods -A

info "checking service endpoint availability when services are deployed"
services=(
  "backend guacamole-service"
  "backend guacd"
  "backend desktop-service"
  "backend debian-service"
  "auth keycloak-service"
)

for item in "${services[@]}"; do
  namespace="${item%% *}"
  service="${item##* }"
  if kubectl get service "$service" -n "$namespace" >/dev/null 2>&1; then
    endpoints="$(kubectl get endpoints "$service" -n "$namespace" -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null || true)"
    if [ -z "$endpoints" ]; then
      printf '[smoke-test] service %s/%s exists but has no endpoints\n' "$namespace" "$service" >&2
      exit 1
    fi
    printf '[smoke-test] service %s/%s has endpoints: %s\n' "$namespace" "$service" "$endpoints"
  else
    printf '[smoke-test] service %s/%s not deployed; skipping endpoint check\n' "$namespace" "$service"
  fi
done

info "smoke test completed successfully"
