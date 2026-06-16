# Mounir Requirements Matrix

## Purpose

This matrix links the cluster foundation tasks from `Cloud.pdf` to the files and commands that were added or corrected in this repository. It focuses on the Kubernetes foundation work that supports Topic 4.2: browser-based Debian desktops through Guacamole on Kubernetes.

The main implementation changes behind this matrix are the corrected cluster configuration path `infra/kind-cluster.yaml`, the declarative namespace manifest `k8s/namespaces.yaml`, the reusable templates in `k8s/base/templates/`, and the validation scripts in `scripts/`.

## Scope

Mounir is responsible for:

- Kubernetes cluster foundation
- multi-node cluster setup
- namespace management
- deployment standards
- labels and selectors
- reusable deployment and service templates
- DNS service discovery
- internal networking validation
- scaling foundation
- cluster-level testing
- reproducibility documentation

This document does not reassign responsibilities from the ingress, Guacamole, desktop backend, authentication or database owners. It references their services only where they are needed to validate cluster-level behavior.

## Requirements Matrix

| Requirement | Status | Evidence | Verification |
| --- | --- | --- | --- |
| Multi-node Kubernetes cluster | Fulfilled | `infra/kind-cluster.yaml` defines one control-plane node and three worker nodes. | `kind create cluster --config infra/kind-cluster.yaml` and `kubectl get nodes -o wide` |
| HA-aware cluster foundation | Partially fulfilled | `infra/kind-cluster.yaml` provides multiple schedulable worker nodes for pod rescheduling tests. It does not provide a redundant Kubernetes control plane. | `./scripts/cluster-test.sh` |
| Namespace management | Fulfilled | `k8s/namespaces.yaml` defines `ingress`, `backend`, `auth` and `db`. | `kubectl apply -f k8s/namespaces.yaml` and `kubectl get namespaces ingress backend auth db` |
| Deployment naming standards | Fulfilled | `docs/mounir/deployment.md` and `k8s/base/templates/deployment.yaml` define the `<app>-deployment` pattern. | Review `docs/mounir/deployment.md`; compare team manifests. |
| Service naming standards | Fulfilled | `docs/mounir/deployment.md` and `k8s/base/templates/service.yaml` define the `<app>-service` pattern. | Review `docs/mounir/deployment.md`; compare team manifests. |
| Labels and selectors | Fulfilled | `k8s/base/templates/deployment.yaml` and `k8s/base/templates/service.yaml` require `app`, `tier` and `project: group7`. | `kubectl get deploy,svc -A --show-labels` |
| Deployment template | Fulfilled | `k8s/base/templates/deployment.yaml` provides a reusable Kubernetes Deployment template. | `sed -n '1,120p' k8s/base/templates/deployment.yaml` |
| Service template | Fulfilled | `k8s/base/templates/service.yaml` provides a reusable ClusterIP Service template. | `sed -n '1,120p' k8s/base/templates/service.yaml` |
| DNS service discovery | Fulfilled | `scripts/dns-test.sh` resolves actual service names used by the stack, including `guacamole-service.backend.svc.cluster.local`, `guacd.backend.svc.cluster.local`, `desktop-service.backend.svc.cluster.local`, `keycloak-service.auth.svc.cluster.local` and `postgres-cluster-rw.db.svc.cluster.local`. | `./scripts/dns-test.sh` |
| Internal networking | Fulfilled | `scripts/smoke-test.sh` checks endpoints for deployed services such as `guacamole-service`, `guacd`, `desktop-service` and `keycloak-service`; `scripts/dns-test.sh` verifies that the same services are reachable through Kubernetes DNS. | `./scripts/smoke-test.sh` and `./scripts/dns-test.sh` |
| Scaling foundation | Fulfilled | `k8s/base/examples/scaling-deployment.yaml` and `k8s/base/examples/scaling-service.yaml` provide the test workload. `scripts/cluster-test.sh` scales `scaling-test-deployment` to 3 replicas and checks service access through `scaling-test-service`. | `./scripts/cluster-test.sh` |
| Pod restart behavior | Fulfilled | `scripts/cluster-test.sh` deletes one pod selected by `app=scaling-test` and waits for `deployment/scaling-test-deployment` to roll out a replacement. | `./scripts/cluster-test.sh` |
| Node-level failure simulation | Documented | `docs/mounir/setup.md` documents cordon and drain validation. | `kubectl cordon`, `kubectl drain`, `kubectl uncordon` as documented. |
| Reproducible Debian 13 deployment | Improved | `docs/mounir/reproducible-debian13-deployment.md` records the dependency order that was needed during redeployment: create the kind cluster, apply namespaces, install CloudNativePG before the database manifests, build local desktop images, then deploy the stack. | Follow the guide from a clean Debian 13 host. |
| README deployment accuracy | Improved | The old instructions referenced paths that did not match the repository layout. The current README uses `infra/kind-cluster.yaml`, `k8s/namespaces.yaml`, `scripts/` and SQL files from `sql/`. | Follow the README Quick Start. |

## Expected Grading Evidence

A reviewer should be able to run:

```bash
kind create cluster --config infra/kind-cluster.yaml
kubectl apply -f k8s/namespaces.yaml
./scripts/smoke-test.sh
./scripts/dns-test.sh
./scripts/cluster-test.sh
```

The checks are intentionally tied to real repository resources:

- The cluster contains at least four nodes.
- The required namespaces exist.
- All ready nodes are schedulable.
- Deployed services such as `guacamole-service`, `guacd`, `desktop-service` and `keycloak-service` have endpoints when they are present.
- Kubernetes DNS resolves the internal service names used by the Guacamole, Keycloak, PostgreSQL and desktop layers.
- `scaling-test-deployment` can be scaled and recovers from pod deletion.

## Remaining Limitations

The kind cluster is a practical multi-node simulation for grading and development. It is HA-aware for workload scheduling and failure testing, but it is not a production-grade Kubernetes control-plane HA setup. A fully redundant control plane would require additional control-plane nodes or a managed Kubernetes environment.
