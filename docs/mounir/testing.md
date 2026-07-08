# Cluster Foundation Testing

## Purpose

This document describes the final validation tests for the cluster foundation work. The tests focus on the parts maintained by Mounir: namespaces, service discovery, basic endpoint checks, scaling examples and pod replacement behavior.

All commands must be run from the repository root.

## Requirements

These tests require a running Kubernetes cluster with `kubectl` configured:

```bash
kubectl cluster-info
kubectl get nodes
```

Expected result:

- the Kubernetes API is reachable
- the kind cluster has one control-plane node and three worker nodes
- required namespaces can be created or already exist

## Smoke Test

Run:

```bash
./scripts/smoke-test.sh
```

What it checks:

- `kubectl` is available
- the Kubernetes API is reachable
- required namespaces exist
- the cluster has at least four nodes
- all nodes are `Ready`
- deployed services have endpoints when those services are present

This test applies `k8s/namespaces.yaml`, so it can create or update the project namespaces. It does not delete pods.

## DNS Test

Run:

```bash
./scripts/dns-test.sh
```

What it checks:

- internal Kubernetes DNS names resolve from the `backend` namespace
- service names use the expected namespace format
- missing optional services are skipped instead of causing false failures

Examples of checked DNS names:

```text
guacamole-service.backend.svc.cluster.local
guacd.backend.svc.cluster.local
desktop-service.backend.svc.cluster.local
debian-service.backend.svc.cluster.local
keycloak-service.auth.svc.cluster.local
postgres-cluster-rw.db.svc.cluster.local
```

This test creates temporary BusyBox pods through `kubectl run --rm`. It does not change deployments or delete existing application pods.

## Cluster Scaling Test

Run:

```bash
./scripts/cluster-test.sh
```

What it checks:

- the cluster has at least four nodes
- `scaling-test-deployment` can scale to three replicas
- Kubernetes creates a replacement pod after one pod is deleted
- `scaling-test-service` stays reachable through an internal request

This test can modify cluster state:

- it may apply `k8s/base/examples/scaling-deployment.yaml`
- it may apply `k8s/base/examples/scaling-service.yaml`
- it scales `scaling-test-deployment`
- it deletes one pod from the scaling test deployment

Use it after the cluster is running and when it is acceptable to test Kubernetes self-healing behavior. For a completely read-only status check, use the manual `kubectl get ...` commands below instead.

## Manual Checks

The scripts cover the main checks, but these commands are useful when reviewing the cluster by hand:

```bash
kubectl get nodes -o wide
kubectl get namespaces
kubectl get pods -A
kubectl get svc -A
kubectl get endpoints -A
```

For troubleshooting one service:

```bash
kubectl describe pod <pod-name> -n <namespace>
kubectl logs <pod-name> -n <namespace>
kubectl get svc <service-name> -n <namespace> -o yaml
```

## Expected Result

After a successful deployment:

- namespaces `ingress`, `backend`, `auth`, `db` and `gitea` exist
- cluster nodes are `Ready`
- deployed Services have endpoints
- internal DNS resolves service names
- the scaling example can scale and recover from pod deletion

## Notes

Older weekly test notes were replaced by these final instructions to keep the submission easier to review. Component-specific tests from other team members are documented in their own folders.
