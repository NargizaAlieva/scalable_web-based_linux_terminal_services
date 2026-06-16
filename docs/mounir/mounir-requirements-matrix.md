# Mounir Requirements Matrix

## Purpose

This document maps the Mounir responsibilities to concrete repository files and verification steps. It is intended for grading and for reproducing the Kubernetes foundation of Topic 4.2, Scalable Web-Based Terminal Services on Linux.

Cluster foundation and deployment standards were implemented and documented by Mounir.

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
| DNS service discovery | Fulfilled | `scripts/dns-test.sh` validates Kubernetes DNS names for deployed services. | `./scripts/dns-test.sh` |
| Internal networking | Fulfilled | `scripts/smoke-test.sh` checks service endpoints; `scripts/dns-test.sh` checks DNS resolution. | `./scripts/smoke-test.sh` and `./scripts/dns-test.sh` |
| Scaling foundation | Fulfilled | `k8s/base/examples/scaling-deployment.yaml` and `scripts/cluster-test.sh` validate scaling behavior. | `./scripts/cluster-test.sh` |
| Pod restart behavior | Fulfilled | `scripts/cluster-test.sh` deletes a pod and verifies replacement through Deployment rollout status. | `./scripts/cluster-test.sh` |
| Node-level failure simulation | Documented | `docs/mounir/setup.md` documents cordon and drain validation. | `kubectl cordon`, `kubectl drain`, `kubectl uncordon` as documented. |
| Reproducible Debian 13 deployment | Improved | `docs/mounir/reproducible-debian13-deployment.md` provides a fresh Debian 13 installation and validation flow. | Follow the guide from a clean Debian 13 host. |
| README deployment accuracy | Improved | `README.md` now references `infra/kind-cluster.yaml`, `k8s/namespaces.yaml`, `scripts/` and `sql/`. | Follow the README Quick Start. |

## Expected Grading Evidence

A reviewer should be able to run:

```bash
kind create cluster --config infra/kind-cluster.yaml
kubectl apply -f k8s/namespaces.yaml
./scripts/smoke-test.sh
./scripts/dns-test.sh
./scripts/cluster-test.sh
```

Expected results:

- The cluster contains at least four nodes.
- The required namespaces exist.
- All ready nodes are schedulable.
- Deployed services have endpoints.
- Kubernetes DNS resolves internal service names.
- A Deployment can be scaled and recovers from pod deletion.

## Remaining Limitations

The kind cluster is a practical multi-node simulation for grading and development. It is HA-aware for workload scheduling and failure testing, but it is not a production-grade Kubernetes control-plane HA setup. A fully redundant control plane would require additional control-plane nodes or a managed Kubernetes environment.
