#!/usr/bin/env bash
set -euo pipefail

info() {
  printf '[dns-test] %s\n' "$1"
}

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    printf '[dns-test] missing required command: %s\n' "$1" >&2
    exit 1
  fi
}

require_command kubectl

info "checking Kubernetes API access"
kubectl cluster-info >/dev/null

info "checking backend namespace"
kubectl get namespace backend >/dev/null

services=(
  "guacamole-service.backend.svc.cluster.local"
  "guacd.backend.svc.cluster.local"
  "desktop-service.backend.svc.cluster.local"
  "debian-service.backend.svc.cluster.local"
  "keycloak-service.auth.svc.cluster.local"
  "postgres-cluster-rw.db.svc.cluster.local"
)

for service in "${services[@]}"; do
  short_name="${service%%.*}"
  namespace="$(printf '%s' "$service" | cut -d. -f2)"
  if kubectl get service "$short_name" -n "$namespace" >/dev/null 2>&1; then
    info "resolving $service"
    kubectl run dns-check \
      --namespace backend \
      --image=busybox:1.36 \
      --restart=Never \
      --rm \
      -i \
      --command -- nslookup "$service"
  else
    printf '[dns-test] service %s/%s not deployed; skipping DNS check\n' "$namespace" "$short_name"
  fi
done

info "DNS validation completed successfully"
