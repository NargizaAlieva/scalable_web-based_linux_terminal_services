# Scalable Web-Based Terminal Services (Group 7)

## Project Overview

This project implements Topic 4.2, a scalable web-based terminal service on Linux. Users access Debian-based XFCE desktops through Apache Guacamole in a browser. The production environment is deployed on Kubernetes and is organized into clearly separated infrastructure layers.

The system is designed for:

- horizontal scalability
- high availability awareness
- reproducible Kubernetes deployment
- clear deployment standards across team-owned components

## Architecture

The system consists of the following layers:

- Ingress layer: NGINX Ingress Controller and routing resources
- Guacamole layer: Apache Guacamole and guacd
- Authentication layer: Keycloak
- Database layer: PostgreSQL via CloudNativePG
- Backend layer: Debian 13, XFCE and xrdp desktop containers

Cluster foundation and deployment standards were implemented and documented by Mounir. This includes the multi-node kind cluster configuration, namespace standards, reusable deployment templates, service templates, DNS validation and cluster-level test scripts.

## Technology Stack

- Debian 13 amd64 as the required grading environment
- Docker Engine from docker.com
- kind for the local multi-node Kubernetes cluster
- kubectl for Kubernetes operations
- NGINX Ingress Controller
- Apache Guacamole
- CloudNativePG for PostgreSQL
- Keycloak for identity management
- Debian 13 with XFCE and xrdp for Linux desktops

## Target Environment

The project is intended to run on the official target environment:

- Debian 13 amd64
- latest Docker Engine from docker.com
- latest kind
- latest kubectl

The commands below are written for a fresh Debian 13 amd64 installation. They may also work on macOS or other Linux distributions, but Debian 13 is the reference environment for grading.

## Repository Structure

```text
infra/
  kind-cluster.yaml

k8s/
  namespaces.yaml
  base/
    templates/
    examples/
  ingress/
  backend/
  auth/
  db/

backend/
  debian/
  desktop/

docs/
  mounir/
  faby/
  altynai/
  nargiza/
  zhanetta/

scripts/
  smoke-test.sh
  dns-test.sh
  cluster-test.sh

sql/
  guacamole-initdb.sql
  guacamole-demo-data.sql
```

## Documentation

The most relevant documentation for Mounir's cluster foundation contribution is:

- [Mounir requirements matrix](docs/mounir/mounir-requirements-matrix.md)
- [Reproducible Debian 13 deployment guide](docs/mounir/reproducible-debian13-deployment.md)
- [Cluster setup documentation](docs/mounir/setup.md)
- [Deployment standards](docs/mounir/deployment.md)
- [Cluster testing documentation](docs/mounir/testing.md)
- [Project structure documentation](docs/mounir/structure.md)

## Quick Start on Debian 13

### 1. Install Required Tools

Install Docker Engine, kubectl and kind as described in:

```text
docs/mounir/reproducible-debian13-deployment.md
```

Verify the tools:

```bash
docker version
kubectl version --client
kind version
```

Expected result:

- Docker client and server are available.
- kubectl prints a client version.
- kind prints its installed version.

### 2. Create the Multi-Node Kubernetes Cluster

```bash
kind create cluster --config infra/kind-cluster.yaml
```

Verify the cluster:

```bash
kubectl get nodes -o wide
```

Expected result:

- one control-plane node
- three worker nodes
- all nodes in `Ready` state

### 3. Create Namespaces

```bash
kubectl apply -f k8s/namespaces.yaml
```

Verify:

```bash
kubectl get namespaces ingress backend auth db
```

Expected result:

- namespaces `ingress`, `backend`, `auth` and `db` exist.

### 4. Install Required Cluster Operators

The PostgreSQL manifests use CloudNativePG custom resources. Install the CloudNativePG operator before applying the database manifests:

```bash
kubectl apply --server-side -f https://raw.githubusercontent.com/cloudnative-pg/cloudnative-pg/release-1.25/releases/cnpg-1.25.0.yaml
kubectl wait --for=condition=Available deployment/cnpg-controller-manager -n cnpg-system --timeout=180s
```

Expected result:

- the CloudNativePG controller deployment is available.

### 5. Build and Load Local Desktop Images

The Kubernetes manifests use local images in kind. Build and load the Debian desktop image before deploying backend resources:

```bash
docker build -t debian-xfce-xrdp:latest backend/debian
kind load docker-image debian-xfce-xrdp:latest --name group7-cluster
```

If the `desktop:latest` backend image is used by the current branch, build and load it as well:

```bash
docker build -t desktop:latest backend/desktop
kind load docker-image desktop:latest --name group7-cluster
```

Expected result:

- kind can start backend pods without `ImagePullBackOff`.

### 6. Deploy Kubernetes Resources

Apply the resources in dependency order:

```bash
kubectl apply -f k8s/db/postgres/
kubectl apply -f k8s/auth/keycloak/
kubectl apply -f k8s/backend/guacamole/
kubectl apply -f k8s/backend/desktop/
kubectl apply -f k8s/backend/debian/
kubectl apply -f k8s/ingress/
```

If local demo data is required for Guacamole, initialize the database using the SQL files in the `sql/` directory, not under `k8s/db/postgres/`:

```bash
kubectl exec -i -n db <postgres-pod> -- psql -U postgres_user -d guacamole_db < sql/guacamole-initdb.sql
kubectl exec -i -n db <postgres-pod> -- psql -U postgres_user -d guacamole_db < sql/guacamole-demo-data.sql
```

Replace `<postgres-pod>` with the active PostgreSQL pod shown by:

```bash
kubectl get pods -n db
```

### 7. Verify the Cluster Foundation

Run the Mounir validation scripts:

```bash
./scripts/smoke-test.sh
./scripts/dns-test.sh
./scripts/cluster-test.sh
```

Expected result:

- required namespaces exist
- cluster has at least four nodes
- required services have endpoints after deployment
- Kubernetes DNS resolves internal service names
- pod restart behavior and scaling behavior can be validated

## Deployment Standards

All Kubernetes resources should follow these standards:

- Deployment name: `<app>-deployment`
- Service name: `<app>-service`, except established upstream service names such as `guacd`
- Required labels: `app`, `tier`, `project: group7`
- Services must select pods through stable labels.
- Internal communication must use Kubernetes Services and DNS names, not hard-coded pod IPs.
- New team services should start from:
  - `k8s/base/templates/deployment.yaml`
  - `k8s/base/templates/service.yaml`

## Mounir Validation Scope

The Mounir contribution is validated by:

- `infra/kind-cluster.yaml`
- `k8s/namespaces.yaml`
- `k8s/base/templates/deployment.yaml`
- `k8s/base/templates/service.yaml`
- `scripts/smoke-test.sh`
- `scripts/dns-test.sh`
- `scripts/cluster-test.sh`
- `docs/mounir/mounir-requirements-matrix.md`
- `docs/mounir/reproducible-debian13-deployment.md`

## Notes

- All services should communicate through Kubernetes DNS.
- Secrets are used for credentials. For a production-quality submission, manually created secrets must be documented or generated by reproducible commands.
- The kind setup simulates a multi-node Kubernetes environment. It is HA-aware for pod scheduling and failover testing, but it does not provide a fully redundant Kubernetes control plane.

## Authors

Group 7 - Cloud Computing Project
