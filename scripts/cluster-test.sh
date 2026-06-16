#!/usr/bin/env bash
set -euo pipefail

info() {
  printf '[cluster-test] %s\n' "$1"
}

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    printf '[cluster-test] missing required command: %s\n' "$1" >&2
    exit 1
  fi
}

wait_for_deployment() {
  namespace="$1"
  deployment="$2"
  kubectl rollout status "deployment/$deployment" -n "$namespace" --timeout=180s
}

require_command kubectl

info "checking Kubernetes API access"
kubectl cluster-info >/dev/null

info "checking multi-node cluster"
kubectl get nodes -o wide

node_count="$(kubectl get nodes --no-headers | wc -l | tr -d ' ')"
if [ "$node_count" -lt 4 ]; then
  printf '[cluster-test] expected at least 4 nodes for the Mounir multi-node foundation, found %s\n' "$node_count" >&2
  exit 1
fi

if kubectl get deployment scaling-test-deployment -n backend >/dev/null 2>&1; then
  info "validating scaling-test-deployment scale up and scale down"
  original_replicas="$(kubectl get deployment scaling-test-deployment -n backend -o jsonpath='{.spec.replicas}')"
  kubectl scale deployment scaling-test-deployment -n backend --replicas=3 >/dev/null
  wait_for_deployment backend scaling-test-deployment
  ready_replicas="$(kubectl get deployment scaling-test-deployment -n backend -o jsonpath='{.status.readyReplicas}')"
  if [ "$ready_replicas" != "3" ]; then
    printf '[cluster-test] expected 3 ready replicas, found %s\n' "${ready_replicas:-0}" >&2
    exit 1
  fi
  kubectl scale deployment scaling-test-deployment -n backend --replicas="$original_replicas" >/dev/null
  wait_for_deployment backend scaling-test-deployment
else
  info "scaling-test-deployment not deployed; applying Mounir scaling example"
  kubectl apply -f k8s/base/examples/scaling-deployment.yaml >/dev/null
  kubectl apply -f k8s/base/examples/scaling-service.yaml >/dev/null
  kubectl scale deployment scaling-test-deployment -n backend --replicas=3 >/dev/null
  wait_for_deployment backend scaling-test-deployment
fi

info "validating pod restart behavior for scaling-test-deployment"
pod_name="$(kubectl get pods -n backend -l app=scaling-test -o jsonpath='{.items[0].metadata.name}')"
kubectl delete pod "$pod_name" -n backend >/dev/null
wait_for_deployment backend scaling-test-deployment
replacement_pod="$(kubectl get pods -n backend -l app=scaling-test -o jsonpath='{.items[0].metadata.name}')"
if [ "$replacement_pod" = "$pod_name" ]; then
  printf '[cluster-test] expected a replacement pod after deletion\n' >&2
  exit 1
fi

info "validating service stability through internal HTTP request"
kubectl run scaling-client \
  --namespace backend \
  --image=busybox:1.36 \
  --restart=Never \
  --rm \
  -i \
  --command -- wget -qO- http://scaling-test-service >/dev/null

info "cluster-level validation completed successfully"
