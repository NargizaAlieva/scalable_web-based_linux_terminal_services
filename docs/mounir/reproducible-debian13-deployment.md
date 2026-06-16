# Reproducible Debian 13 Deployment Guide

## Purpose

This guide documents the deployment path that was corrected for the Group 7 Kubernetes setup. Earlier instructions pointed to files that were no longer in the documented location, for example the cluster configuration was described as `k8s/kind-cluster.yaml` although the repository uses `infra/kind-cluster.yaml`.

The guide focuses on the cluster foundation work: creating the multi-node kind cluster, applying the shared namespaces, installing required cluster dependencies, loading local images into kind and running the validation scripts from `scripts/`.

## Prerequisites

Use a fresh Debian 13 amd64 installation with a user account that can run `sudo`.

Required tools:

- Docker Engine from docker.com
- kubectl
- kind
- Git
- curl

## Install System Packages

```bash
sudo apt update
sudo apt install -y ca-certificates curl gnupg git
```

This installs the basic tools needed before Docker, kubectl and kind are added.

## Install Docker Engine

```bash
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/debian/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg

echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian trixie stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list >/dev/null

sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo systemctl enable --now docker
sudo usermod -aG docker "$USER"
```

Log out and log in again so the Docker group membership is active.

Verification:

```bash
docker run --rm hello-world
docker version
```

The important check is that Docker works for the user account after logging in again. If `docker run --rm hello-world` still requires `sudo`, the group membership has not been applied yet.

## Install kubectl

```bash
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
chmod +x kubectl
sudo mv kubectl /usr/local/bin/kubectl
```

Verification:

```bash
kubectl version --client
```

This only verifies the local client. The Kubernetes API check happens after the kind cluster has been created.

## Install kind

```bash
curl -Lo kind https://kind.sigs.k8s.io/dl/latest/kind-linux-amd64
chmod +x kind
sudo mv kind /usr/local/bin/kind
```

Verification:

```bash
kind version
```

The `kind` binary is required because the repository provides a kind-specific multi-node cluster file in `infra/kind-cluster.yaml`.

## Clone the Repository

```bash
git clone <repository-url>
cd 20261_group_07
```

Replace `<repository-url>` with the project repository URL.

After cloning, the working directory must contain `README.md`, `infra/`, `k8s/`, `docs/` and `scripts/`. These paths are used directly by the deployment and validation commands below.

## Create the Multi-Node Cluster

```bash
kind create cluster --config infra/kind-cluster.yaml
```

Verification:

```bash
kubectl get nodes -o wide
```

Expected result:

- `group7-cluster-control-plane` is `Ready`.
- Three worker nodes are `Ready`.
- The cluster has at least four nodes.

## Create Namespaces

```bash
kubectl apply -f k8s/namespaces.yaml
kubectl get namespaces ingress backend auth db
```

Expected result:

- The namespaces `ingress`, `backend`, `auth` and `db` exist.

## Install CloudNativePG

The PostgreSQL database manifests use the CloudNativePG `Cluster` custom resource. This step is required because `k8s/db/postgres/cnpg-cluster.yaml` uses `apiVersion: postgresql.cnpg.io/v1`; applying it before the operator is installed would fail because the CRD is missing.

```bash
kubectl apply --server-side -f https://raw.githubusercontent.com/cloudnative-pg/cloudnative-pg/release-1.25/releases/cnpg-1.25.0.yaml
kubectl wait --for=condition=Available deployment/cnpg-controller-manager -n cnpg-system --timeout=180s
```

Expected result:

- The CloudNativePG controller is available in namespace `cnpg-system`.

## Build Local Desktop Images

The repository contains Debian-based desktop images. Mounir does not own the desktop runtime, but the local images must be available in kind for reproducible cluster validation.

Two image names appear in the repository: `backend/debian/Dockerfile` builds `debian-xfce-xrdp:latest`, while `k8s/backend/desktop/deployment.yaml` expects `desktop:latest`. Loading both images avoids `ImagePullBackOff` during a clean kind deployment.

```bash
docker build -t debian-xfce-xrdp:latest backend/debian
kind load docker-image debian-xfce-xrdp:latest --name group7-cluster
```

If the branch uses `desktop:latest`, also run:

```bash
docker build -t desktop:latest backend/desktop
kind load docker-image desktop:latest --name group7-cluster
```

Check the backend pods after deployment with `kubectl get pods -n backend`. Image-related failures usually show up as `ImagePullBackOff` or `ErrImagePull`.

## Deploy Project Resources

Apply resources in dependency order:

```bash
kubectl apply -f k8s/db/postgres/
kubectl apply -f k8s/auth/keycloak/
kubectl apply -f k8s/backend/guacamole/
kubectl apply -f k8s/backend/desktop/
kubectl apply -f k8s/backend/debian/
kubectl apply -f k8s/ingress/
```

The order matters. Namespaces are created first through `k8s/namespaces.yaml`. CloudNativePG is installed before `k8s/db/postgres/`, and backend images are loaded before the desktop deployments are applied.

Verification:

```bash
kubectl get pods -A
kubectl get svc -A
kubectl get endpoints -A
```

Use the endpoint output to check whether Services actually select pods. For example, `guacamole-service`, `guacd`, `desktop-service`, `keycloak-service` and `postgres-cluster-rw` should have endpoints once their workloads are running.

## Initialize Guacamole Database When Required

The SQL files are located in the `sql/` directory. This was corrected because the deployment instructions previously referred to SQL files under `k8s/db/postgres/`, which does not match the repository layout.

```bash
kubectl get pods -n db
kubectl exec -i -n db <postgres-pod> -- psql -U postgres_user -d guacamole_db < sql/guacamole-initdb.sql
kubectl exec -i -n db <postgres-pod> -- psql -U postgres_user -d guacamole_db < sql/guacamole-demo-data.sql
```

Replace `<postgres-pod>` with the active PostgreSQL pod.

Expected result:

- Guacamole tables are created.
- Demo connection data is inserted when required for manual integration tests.

## Run Mounir Validation Scripts

### Smoke Test

```bash
./scripts/smoke-test.sh
```

The smoke test checks the parts of the cluster foundation that should be visible after deployment:

- Kubernetes API is reachable.
- Required namespaces exist.
- At least four nodes are present.
- Ready nodes are healthy.
- Deployed services have endpoints.

### DNS Test

```bash
./scripts/dns-test.sh
```

The DNS test uses the service names configured in the Kubernetes manifests:

- `guacamole-service.backend.svc.cluster.local`
- `guacd.backend.svc.cluster.local`
- `desktop-service.backend.svc.cluster.local`
- `debian-service.backend.svc.cluster.local`
- `keycloak-service.auth.svc.cluster.local`
- `postgres-cluster-rw.db.svc.cluster.local`

Services that are not deployed are reported as skipped instead of causing false failures. This is intentional because `debian-service` and `desktop-service` may not both be active in every local test run.

### Cluster Test

```bash
./scripts/cluster-test.sh
```

The cluster test applies or reuses the scaling example in `k8s/base/examples/`, then verifies:

- The cluster has at least four nodes.
- The scaling test Deployment can scale to three replicas.
- Kubernetes replaces a deleted pod.
- The scaling test Service remains reachable inside the cluster.

## Cleanup

```bash
kind delete cluster --name group7-cluster
```

Expected result:

- The local kind cluster is removed.

## Known Limitations

The local kind setup provides a multi-node Kubernetes simulation suitable for development, grading and cluster-level workload testing. It does not provide a fully redundant Kubernetes control plane. The documented HA validation therefore focuses on workload scheduling, pod restart behavior, service discovery and scaling behavior.
