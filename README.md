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

## Team Responsibilities

The project is divided into architectural layers with dedicated ownership. Each layer is documented separately and integrated through Kubernetes Services, DNS-based service discovery and shared deployment standards.

| Contributor | Responsibility Area | Key Contributions |
| --- | --- | --- |
| Mounir | Cluster foundation and deployment standards | Multi-node kind cluster, namespaces, reusable Deployment/Service templates, labels/selectors, DNS validation, cluster-level test scripts and reproducibility documentation. |
| Faby | Ingress, load balancing and external access | NGINX Ingress concepts, routing configuration, Guacamole browser route, ingress access tests and load-balancing documentation. |
| Altynai | Guacamole layer and session access integration | Guacamole and guacd deployment documentation, browser access flow, Keycloak/OIDC integration, PostgreSQL-backed permissions and desktop backend connectivity. |
| Zhanetta | Desktop backend and runtime environment | Debian 13 desktop container, XFCE, xrdp, Kubernetes desktop Deployment/Service, Guacamole RDP integration, scaling and recovery validation. |
| Nargiza | Identity, database and persistence | Keycloak, PostgreSQL, database schema/validation, persistence concepts, authentication flow and Keycloak-Guacamole integration documentation. |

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
  user-sync/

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
  guacamole-setup.sql
```

## Documentation

Project documentation is organized by architecture layer and responsibility area.

### Cluster Foundation and Deployment Standards

- [Mounir requirements matrix](docs/mounir/mounir-requirements-matrix.md)
- [Reproducible Debian 13 deployment guide](docs/mounir/reproducible-debian13-deployment.md)
- [Cluster setup documentation](docs/mounir/setup.md)
- [Deployment standards](docs/mounir/deployment.md)
- [Cluster testing documentation](docs/mounir/testing.md)
- [Project structure documentation](docs/mounir/structure.md)

### Ingress and External Access

- [Faby deployment documentation](docs/faby/deployment.md)
- [Faby setup documentation](docs/faby/setup.md)
- [Faby testing documentation](docs/faby/testing.md)
- [Faby installation notes](docs/faby/installation.md)

### Guacamole Access Layer

- [Altynai deployment documentation](docs/altynai/deployment.md)
- [Altynai setup documentation](docs/altynai/setup.md)
- [Altynai structure documentation](docs/altynai/structure.md)
- [Altynai testing documentation](docs/altynai/testing.md)

### Desktop Backend Layer

- [Zhanetta deployment documentation](docs/zhanetta/deployment.md)
- [Zhanetta setup documentation](docs/zhanetta/setup.md)
- [Zhanetta structure documentation](docs/zhanetta/structure.md)
- [Zhanetta testing documentation](docs/zhanetta/testing.md)

### Identity, Database and Persistence

- [Nargiza deployment documentation](docs/nargiza/deployment.md)
- [Nargiza setup documentation](docs/nargiza/setup.md)
- [Nargiza structure documentation](docs/nargiza/structure.md)
- [Nargiza testing documentation](docs/nargiza/testing.md)

### Integration Flow

```text
Browser
  -> NGINX Ingress
  -> Guacamole
  -> Keycloak / PostgreSQL
  -> guacd
  -> Debian XFCE xrdp desktop backend
```

Internal communication is based on Kubernetes Services and DNS names. The shared cluster foundation, namespaces, templates and validation scripts are documented in the Mounir cluster foundation documentation.

## Quick Start on Debian 13

For complete tool installation and reproducibility details, see [docs/mounir/reproducible-debian13-deployment.md](docs/mounir/reproducible-debian13-deployment.md).

### 1. Verify Required Tools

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
kubectl get nodes -o wide
```

Expected result:

- one control-plane node
- three worker nodes
- all nodes in `Ready` state

### 3. Create Namespaces

```bash
kubectl apply -f k8s/namespaces.yaml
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

docker build -t user-sync:latest backend/user-sync/
kind load docker-image user-sync:latest --name group7-cluster
```

If the `desktop:latest` backend image is used by the current branch, build and load it as well:

```bash
docker build -t desktop:latest backend/desktop
kind load docker-image desktop:latest --name group7-cluster
```

Expected result:

- kind can start backend pods without `ImagePullBackOff`.

### 6. Deploy Kubernetes Resources

Create the OIDC secret for Guacamole:

```bash
kubectl create secret generic guacamole-oidc-secret -n backend \
  --from-literal=OPENID_CLIENT_SECRET= \
  --dry-run=client -o yaml | kubectl apply -f -
```

Apply all resources (`--server-side` is required for CloudNativePG):

```bash
kubectl apply -R -f ./k8s --server-side
```

Wait for the PostgreSQL cluster to become healthy (may take 2–3 minutes):

```bash
kubectl get cluster -n db -w
```

Expected:

```
NAME               INSTANCES   READY   STATUS                    PRIMARY
postgres-cluster   3           3       Cluster in healthy state   postgres-cluster-1
```

Initialize the Guacamole database:

**Linux/macOS:**
```bash
kubectl exec -i postgres-cluster-1 -n db -- bash -c "PGPASSWORD=strongpassword psql -h 127.0.0.1 -U postgres_user -d guacamole_db" < sql/guacamole-initdb.sql
kubectl exec -i postgres-cluster-1 -n db -- bash -c "PGPASSWORD=strongpassword psql -h 127.0.0.1 -U postgres_user -d guacamole_db" < sql/guacamole-setup.sql
```

**PowerShell (Windows):**
```powershell
Get-Content sql/guacamole-initdb.sql | kubectl exec -n db -i postgres-cluster-1 -- bash -c "PGPASSWORD=strongpassword psql -h 127.0.0.1 -U postgres_user -d guacamole_db"
Get-Content sql/guacamole-setup.sql | kubectl exec -n db -i postgres-cluster-1 -- bash -c "PGPASSWORD=strongpassword psql -h 127.0.0.1 -U postgres_user -d guacamole_db"
```

Restart deployments after all resources are applied:

```bash
kubectl rollout restart deployment desktop-deployment -n backend
kubectl rollout restart deployment guacamole-deployment -n backend
kubectl rollout restart deployment keycloak-deployment -n auth
kubectl rollout restart deployment user-sync -n auth
```

### 7. Run Project Validation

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

## Known Limitations

- The kind setup simulates a multi-node Kubernetes environment. It is HA-aware for pod scheduling and failover testing, but it does not provide a fully redundant Kubernetes control plane.
- Some secrets are required for full-stack authentication and Guacamole integration. For production-quality operation, manually created secrets must be generated by reproducible commands or managed through a secure secret workflow.
- The full platform depends on team-owned components across ingress, Guacamole, desktop backend, authentication and database layers. A complete grading run should validate all layers together after the dependency order in this README has been followed.

## Author

Group 7 - Mounir Smai 
