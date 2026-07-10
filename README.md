# Scalable Web-Based Terminal Services (Group 7)

## Project Overview

This project implements Topic 4.2, a scalable web-based terminal service on Linux. Users access Debian-based XFCE desktops through Apache Guacamole in a browser. The production environment is deployed on Kubernetes and is organized into clearly separated infrastructure layers.

The system is designed for:

- horizontal scalability
- high availability awareness
- reproducible Kubernetes deployment
- clear deployment standards across team-owned components

## Architecture

The system is split into a few main components:

- Ingress layer: NGINX Ingress Controller routes browser traffic into the cluster.
- Guacamole layer: Apache Guacamole provides the browser UI, and guacd handles the remote desktop proxy connection.
- Authentication layer: Keycloak manages login and OpenID Connect authentication.
- Database layer: PostgreSQL via CloudNativePG stores Keycloak and Guacamole data.
- Backend layer: Debian 13 desktop containers provide XFCE and xrdp sessions.

## Team Members

The project work was split by architecture layer.

| Name | GitLab | Responsibilities |
| --- | --- | --- |
| Mounir Smai | [Mounir Smai](https://gitlab.hof-university.de/Nirocode) | Cluster foundation, namespaces, shared templates, DNS validation, test scripts, Docker Compose, Gitea and CI/CD foundation. |
| Fabiola Cabrelle Simo Fodjo | [Fabiola Cabrelle Simo Fodjo](https://gitlab.hof-university.de/fsimofodjo) | Ingress, load balancing, external access, Guacamole browser route and ingress testing. |
| Altynai Munduzbaeva | [Altynai Munduzbaeva](https://gitlab.hof-university.de/amunduzbaeva)<br>[Earlier GitHub account](https://github.com/Altynaim6) | Guacamole and guacd layer, browser access flow, OIDC integration and desktop backend connection. |
| Zhanetta Tynymbekova | [Zhanetta Tynymbekova](https://gitlab.hof-university.de/Zhanetta) | Debian desktop backend, XFCE, xrdp, Kubernetes desktop deployment, scaling and recovery validation. |
| Nargiza Alieva | [Nargiza Alieva](https://gitlab.hof-university.de/nalieva) | Keycloak, PostgreSQL, persistence, database validation and Keycloak-Guacamole integration. |

### Commit Attribution Note

All commits authored as `Zhanetta11` or `Zhanetta Tynymbekova` with the email
`tynymbekova1112@gmail.com` belong to Zhanetta Tynymbekova
([Zhanetta](https://gitlab.hof-university.de/Zhanetta) on GitLab). The commits
were made with her GitHub account identity, and this email could not be added
to GitLab account afterwards, so GitLab does not link these commits to her
GitLab profile automatically.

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

Important repository folders:

```text
.gitea/
  workflows/            CI/CD: validate, build-deploy and per-layer test workflows

infra/
  kind-cluster.yaml

k8s/
  kustomization.yaml    production Kustomization (deployed resources only)
  namespaces.yaml
  base/
    templates/
    examples/
  ingress/
  backend/              desktop, guacamole and guacd manifests
  auth/                 keycloak and user-sync manifests
  db/                   CloudNativePG cluster, MinIO, network policies
  devops/
    gitea/              Gitea, Actions runner and registry platform

backend/                Dockerfiles (all custom images build FROM debian:13)
  debian/               standalone desktop demo image (not in the Kustomization)
  desktop/              XFCE + xrdp desktop image
  keycloak/             Keycloak built from the upstream release tarball
  postgres/             PostgreSQL image for CloudNativePG
  user-sync/            Keycloak-to-desktop Linux account synchronization

docker/
  dev/                  Docker Compose init scripts (postgres bootstrap)
docker-compose.yml      development environment
.env.example            development environment variables template

docs/
  full-project-setup.md complete step-by-step setup and test guide
  mounir/  faby/  altynai/  nargiza/  zhanetta/

scripts/
  smoke-test.sh
  dns-test.sh
  cluster-test.sh
  setup/
    configure-secrets.sh
    init-guacamole-db.sh
    generate-minio-tls.sh
    generate-guacamole-tls.sh
    generate-keycloak-tls.sh
    sync-postgres-ca.sh

sql/
  guacamole-initdb.sql  upstream Guacamole schema
  guacamole-setup.sql   project connection, group and permissions
  archive/

tests/
  auth/
    test-auth.sh        Keycloak/user-sync HA and RBAC suite
  db/
    test-db.sh          PostgreSQL failover and backup suite
  desktop/
    test-desktop.sh
  guacamole/
    test-guacamole.sh
```

Short explanation:

- `.gitea/workflows/` contains the CI/CD pipelines executed by Gitea Actions.
- `infra/` contains the kind cluster configuration.
- `k8s/` contains Kubernetes manifests, grouped by system layer; only
  `k8s/kustomization.yaml` resources are deployed to production.
- `backend/` contains the project Dockerfiles, all based on Debian 13.
- `docker/` and `docker-compose.yml` form the local development environment.
- `sql/` contains Guacamole database initialization and setup SQL.
- `scripts/` contains cluster setup, validation and HA test scripts.
- `tests/` contains component-level test scripts.
- `docs/` contains the complete setup guide and per-member documentation.

## Documentation

Project documentation is organized by architecture layer and responsibility area.

### AI Usage

- [Mounir AI usage documentation](docs/mounir/ai-usage.md)
- [Faby AI usage documentation](docs/faby/testing.md#use-of-artificial-intelligence)
- [Altynai AI usage documentation](docs/altynai/ai-usage.md)
- [Zhanetta AI usage documentation](docs/zhanetta/ai-usage.md)
- [Nargiza AI usage documentation](docs/nargiza/ai-usage.md)

### Cluster Foundation and Deployment Standards (Mounir Smai)

- [Requirements matrix](docs/mounir/requirements-matrix.md)
- [Reproducible Debian 13 deployment guide](docs/mounir/reproducible-debian13-deployment.md)
- [Cluster setup documentation](docs/mounir/setup.md)
- [Deployment standards](docs/mounir/deployment.md)
- [Cluster testing documentation](docs/mounir/testing.md)
- [Project structure documentation](docs/mounir/structure.md)
- [Docker Compose development environment](docs/mounir/docker-compose-development.md)
- [Gitea platform documentation](docs/mounir/gitea-platform.md)
- [Gitea Actions CI/CD foundation](docs/mounir/cicd-foundation.md)

### Ingress and External Access (Fabiola Cabrelle Simo Fodjo)

- [Faby deployment documentation](docs/faby/deployment.md)
- [Faby setup documentation](docs/faby/setup.md)
- [Faby testing documentation](docs/faby/testing.md)
- [Faby installation notes](docs/faby/installation.md)

### Guacamole Access Layer (Altynai Munduzbaeva)

- [Altynai deployment documentation](docs/altynai/deployment.md)
- [Altynai setup documentation](docs/altynai/setup.md)
- [Altynai structure documentation](docs/altynai/structure.md)
- [Altynai testing documentation](docs/altynai/testing.md)

### Desktop Backend Layer (Zhanetta Tynymbekova)

- [Zhanetta deployment documentation](docs/zhanetta/deployment.md)
- [Zhanetta setup documentation](docs/zhanetta/setup.md)
- [Zhanetta structure documentation](docs/zhanetta/structure.md)
- [Zhanetta testing documentation](docs/zhanetta/testing.md)
- [Zhanetta persistence documentation](docs/zhanetta/persistence.md)
- [Zhanetta scaling report](docs/zhanetta/scaling-report.md)
- [Zhanetta troubleshooting guide](docs/zhanetta/troubleshooting.md)

### Identity, Database and Persistence (Nargiza Alieva)

- [Nargiza deployment documentation](docs/nargiza/deployment.md)
- [Nargiza authentication setup documentation](docs/nargiza/auth/setup.md)
- [Nargiza authentication structure documentation](docs/nargiza/auth/structure.md)
- [Nargiza authentication testing documentation](docs/nargiza/auth/testing.md)
- [Automatic user provisioning workflow](docs/nargiza/user-sync-workflow.md)
- [Secret generation workflow](docs/nargiza/configure-secrets-workflow.md)
- [Nargiza database setup documentation](docs/nargiza/db/setup.md)
- [Nargiza database structure documentation](docs/nargiza/db/structure.md)
- [Nargiza database testing documentation](docs/nargiza/db/testing.md)
- [PostgreSQL recovery test](docs/nargiza/db/recovery.md)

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
The most detailed step-by-step walkthrough — including Windows/PowerShell
variants, verification commands for every stage and a troubleshooting section
— is [docs/full-project-setup.md](docs/full-project-setup.md); this Quick
Start follows the same order in condensed form.

Installation and deployment overview:

1. Install Docker, kubectl and kind.
2. Create the local multi-node kind cluster.
3. Create the project namespaces.
4. Install required cluster components such as CloudNativePG, NGINX Ingress and Metrics Server.
5. Build and load local desktop images into kind.
6. Create project secrets and apply the Kubernetes manifests.
7. Run the validation scripts.

### 1. Verify Required Tools

```bash
docker version
docker compose version
kubectl version --client
kind version
openssl version
```

Expected result:

- Docker client and server are available.
- Docker Compose and openssl print their versions (Compose runs the
  development environment; openssl is used by the secret and TLS scripts).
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

Install the NGINX Ingress Controller and Metrics Server. Metrics Server is
required by the HPAs:

```bash
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml

# The upstream manifest does not reliably pin the controller to the
# control-plane node, but only the control-plane has hostPort 80/443
# mapped (see infra/kind-cluster.yaml). Without this, the controller can
# be scheduled onto a worker node and keycloak.local/hello.local will
# accept TCP connections but return no HTTP response.
kubectl patch deployment ingress-nginx-controller -n ingress-nginx --type=merge \
  -p '{"spec":{"template":{"spec":{"nodeSelector":{"kubernetes.io/os":"linux","ingress-ready":"true"}}}}}'
kubectl rollout status deployment/ingress-nginx-controller -n ingress-nginx --timeout=180s
```

Make the ingress controller highly available: one replica per node plus a
PodDisruptionBudget. All nodes carry the `ingress-ready=true` label via
`infra/kind-cluster.yaml`; if the cluster was created from an older config,
label the workers first:

```bash
kubectl label node group7-cluster-worker group7-cluster-worker2 group7-cluster-worker3 \
  ingress-ready=true --overwrite

kubectl patch deployment ingress-nginx-controller -n ingress-nginx \
  --patch-file k8s/ingress/ingress-ha-patch.yaml
kubectl apply -f k8s/ingress/ingress-nginx-pdb.yaml
kubectl rollout status deployment/ingress-nginx-controller -n ingress-nginx --timeout=180s
```

Expected result: `kubectl get pods -n ingress-nginx -o wide` shows one
controller pod on every node, and `kubectl get pdb -n ingress-nginx` shows
`MIN AVAILABLE 2`. Note that host ports 80/443 are mapped only to the
control-plane node (see `infra/kind-cluster.yaml`), so external traffic
always enters there; the extra replicas protect against pod failures and
node drains, not against loss of the control-plane node itself.

Install the Metrics Server:

```bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
kubectl patch deployment metrics-server -n kube-system --type=json \
  -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
kubectl rollout status deployment/metrics-server -n kube-system --timeout=180s
```

### 5. Build and Load Local Desktop Images

The Kubernetes manifests use local images in kind. Build and load the images
used by the production Kustomization:

```bash
docker build -t desktop:1.0 backend/desktop
kind load docker-image desktop:1.0 --name group7-cluster

docker build -t user-sync:1.0 backend/user-sync/
kind load docker-image user-sync:1.0 --name group7-cluster
```

Optional: `backend/debian` contains the standalone demo variant of the desktop
image (`debian-xfce-xrdp:latest`). Its deployment is not part of the
production Kustomization, so this build can be skipped for a grading run.

Expected result:

- kind can start backend pods without `ImagePullBackOff`.

Build and load the Debian 13 based Keycloak and PostgreSQL images. Both are
built from the official upstream distributions (Keycloak's GitHub release
tarball, Debian's `postgresql` package) rather than the upstream containers,
per the assignment's requirement to build custom images on Debian 13:

```bash
docker build -t keycloak-debian13:26.6.3 backend/keycloak/
kind load docker-image keycloak-debian13:26.6.3 --name group7-cluster

docker build -t postgres-debian13:17.2 backend/postgres/
kind load docker-image postgres-debian13:17.2 --name group7-cluster
```

Both images were tested in isolation before being wired into the production
manifests: Keycloak for clustering, health probes and OIDC login; PostgreSQL
for bootstrap, 3-way replication, failover, WAL archiving and backup/restore
against MinIO. MinIO itself intentionally keeps the official `minio/minio`
image, since it is not a mandatory Debian 13 component for this topic.

### 6. Deploy Kubernetes Resources

Deployment is done through the production Kustomization in `k8s/`. The main dependency order is:

- cluster and namespaces first
- CloudNativePG before PostgreSQL resources
- local backend images before backend deployments
- secrets before application pods
- database initialization after PostgreSQL is ready

Create or reconcile all project Secrets. Existing values are preserved;
missing values are generated without being printed. Values may be supplied
through the environment when deterministic credentials are required:

```bash
bash scripts/setup/configure-secrets.sh
```

Supported overrides include `POSTGRES_PASSWORD`,
`POSTGRES_SUPERUSER_PASSWORD`, `KEYCLOAK_ADMIN_PASSWORD`,
`GUACAMOLE_OIDC_CLIENT_SECRET`, `MINIO_ACCESS_KEY`, `MINIO_SECRET_KEY`, and
`DESKTOP_PASSWORD`. The production Kustomization deliberately excludes the
example Secret manifests committed under `k8s/`.

Generate the TLS certificate for the in-cluster MinIO backup store. This step
is required: the MinIO deployment mounts the resulting `minio-tls` Secret and
PostgreSQL WAL archiving verifies it, so backups never travel over plaintext
HTTP:

```bash
bash scripts/setup/generate-minio-tls.sh
```

Optionally generate self-signed TLS certificates for the Guacamole and Keycloak
ingresses, so `https://hello.local/guacamole/` and
`https://keycloak.local/auth/` are also available. The plain HTTP routes keep
working without them. The scripts generate local development certificates with
4096-bit RSA keys, SHA-256 signatures, Subject Alternative Names, and server
authentication key usage:

```bash
bash scripts/setup/generate-guacamole-tls.sh
bash scripts/setup/generate-keycloak-tls.sh
```

### Windows Git Bash compatibility

When running the Guacamole TLS generation script from Git Bash on Windows, MSYS may incorrectly convert the OpenSSL subject argument:

```text
/CN=hello.local/O=group7
```

As a result, the script may stop during certificate generation, and the Kubernetes TLS Secret will not be created.

Run the script with path conversion disabled only for the certificate subject:

```bash
MSYS2_ARG_CONV_EXCL='/CN=' bash scripts/setup/generate-guacamole-tls.sh
```

Verify that the Secret was created successfully:

```bash
kubectl get secret guacamole-tls-secret -n backend
```

Expected output:

```text
NAME                     TYPE                DATA   AGE
guacamole-tls-secret     kubernetes.io/tls   2      ...
```

On Linux and macOS, the script can be executed normally:

```bash
bash scripts/setup/generate-guacamole-tls.sh
```


Generated values are never printed by the script. **Retrieve the Keycloak admin
password** from the live Secret when you need to log in to the Keycloak admin
console:

```bash
kubectl get secret keycloak-secret -n auth -o jsonpath='{.data.KEYCLOAK_ADMIN_PASSWORD}' | base64 -d
```

Apply the production Kustomization (`--server-side` is required for
CloudNativePG). Do not recursively apply the complete `k8s/` tree because that
tree also contains examples, templates, archived files and the raw Keycloak
realm export:

```bash
kubectl apply --server-side -k ./k8s
```

Wait for the PostgreSQL cluster to become healthy (may take 2–3 minutes):

```bash
kubectl wait --for=condition=complete job/minio-init -n db --timeout=180s
kubectl wait --for=condition=Ready cluster/postgres-cluster -n db --timeout=300s
kubectl get cluster postgres-cluster -n db
```

Expected:

```
NAME               INSTANCES   READY   STATUS                    PRIMARY
postgres-cluster   3           3       Cluster in healthy state   postgres-cluster-1
```

Sync the PostgreSQL CA certificate into the auth namespace. Keycloak connects
to PostgreSQL with `sslmode=verify-full` and its pods wait in
`ContainerCreating` until this Secret exists:

```bash
bash scripts/setup/sync-postgres-ca.sh
```

Once MinIO and PostgreSQL are ready, enable the immediate and daily database
backup. It is intentionally excluded from the main Kustomization so the first
backup cannot race bucket creation:

```bash
kubectl apply -f k8s/db/postgres/cnpg-scheduled-backup.yaml
```

Initialize or reconcile the Guacamole database. The script discovers the
current CNPG primary, reads the application password from the Kubernetes Secret,
loads the base schema only when absent and safely reapplies project settings:

```bash
bash scripts/setup/init-guacamole-db.sh
```

Keycloak startup import creates the realm only when it does not already exist.
After changing `group7-realm.json` in an existing environment, explicitly
re-import or migrate the realm through the Keycloak Admin API; restarting the
pods alone does not update an existing realm.

Wait for all application workloads to become ready:

```bash
kubectl rollout status deployment/keycloak-deployment -n auth --timeout=300s
kubectl rollout status deployment/guacd-deployment -n backend --timeout=300s
kubectl rollout status deployment/guacamole-deployment -n backend --timeout=300s
kubectl rollout status deployment/desktop-deployment -n backend --timeout=300s
kubectl rollout status deployment/gitea-deployment -n gitea --timeout=300s

kubectl get pods -A
```

All project pods should be `Running` and Ready; completed Jobs show
`Completed`.

### 7. Run Project Validation

The validation scripts give a quick check that the cluster foundation and main services are usable after deployment.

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

Testing overview:

- `scripts/smoke-test.sh` checks namespaces, nodes and service endpoints.
- `scripts/dns-test.sh` checks internal Kubernetes DNS names.
- `scripts/cluster-test.sh` checks scaling and pod replacement behavior.
- `tests/desktop/test-desktop.sh` checks the desktop backend.
- `tests/guacamole/test-guacamole.sh` checks the Guacamole layer.
- `.gitea/workflows/guacamole-tests.yaml` validates the Guacamole manifests and sync script in CI.

Run the component test suites after the foundation checks. They validate the
deployed desktop and Guacamole workloads end to end (readiness, service
reachability, persistence, HPA/PDB/NetworkPolicy, self-healing) and may
restart or delete single pods on purpose:

```bash
bash tests/desktop/test-desktop.sh
bash tests/guacamole/test-guacamole.sh
```

Finally run the HA/failover suites. They intentionally delete Keycloak and
PostgreSQL pods and wait for Kubernetes and CloudNativePG to recover them, so
use them only on this disposable local cluster:

```bash
bash tests/auth/test-auth.sh
bash tests/db/test-db.sh
```

### 8. Access the Application

Add the ingress hostnames to `/etc/hosts` (on Windows:
`C:\Windows\System32\drivers\etc\hosts`):

```text
127.0.0.1 hello.local
127.0.0.1 keycloak.local
127.0.0.1 gitea.local
```

Then open the Guacamole web interface in a browser:

```text
http://hello.local/guacamole/
```

The browser is redirected to Keycloak for OIDC login. Log in with the seeded
development user `testuser` / `test123` (any user created later in Keycloak
gains access automatically through the `/all-users` default group). Note that
the `user-sync` service creates the matching Linux account in the desktop
pods on a ~30-second loop: if a desktop session for a freshly created user
fails right after the first login, wait half a minute and reconnect. After
successful authentication, the "XFCE Desktop" connection is displayed and a
desktop session can be started directly in the browser. Each user can hold
one active desktop session at a time; a second login attempt as the same
user is rejected until the first session is closed. If the self-signed TLS
certificates were generated in step 6, Guacamole is also available at
`https://hello.local/guacamole/` and Keycloak at `https://keycloak.local/auth/`
(the browser shows a certificate warning for the self-signed certificates).

#### To access the Keycloak administration console directly, open:

```text
http://keycloak.local/auth/
```

If the self-signed Keycloak TLS certificate was generated, the HTTPS endpoint is also available:

```text
https://keycloak.local/auth/
```

Retrieve the Keycloak administrator password from the Kubernetes Secret:

```bash
kubectl get secret keycloak-secret -n auth \
  -o jsonpath='{.data.KEYCLOAK_ADMIN_PASSWORD}' | base64 -d
```

## Docker Compose Development

The local development environment is defined in `docker-compose.yml`. It starts PostgreSQL, Keycloak, Guacamole, guacd and the desktop container on a shared Docker network. The desktop container provisions the two development users from the imported realm (`testuser` and `guacadmin`) so the complete OIDC-to-RDP flow can be tested locally.

```bash
cp .env.example .env
# --build keeps the locally built images (desktop, keycloak) in sync with the
# repository; a plain "up -d" would silently reuse stale images.
docker compose up -d --build
docker compose ps
```

Local access:

- Guacamole: `http://localhost:8080/guacamole/` — log in with the seeded
  realm user `testuser` / `test123`
- Keycloak admin console: `http://localhost:8081/` — user `admin`, password
  from `KEYCLOAK_ADMIN_PASSWORD` in your `.env` (default:
  `change-me-keycloak`). The effective value of a running container can be
  read with `docker exec group7-keycloak printenv KEYCLOAK_ADMIN_PASSWORD`.
  Note that these development credentials are independent from the Kubernetes
  cluster, whose Keycloak password is generated by `configure-secrets.sh`.
- RDP test port: `localhost:3389`

Keycloak imports the realm and creates the admin account only into an empty
database. If an older development volume contains a previous realm
configuration or an administrator created with an older password, later
`.env` changes have no effect until the development data is recreated:

```bash
docker compose down -v
docker compose up -d --build
```

Stop the environment:

```bash
docker compose down
```

For details and required placeholder secrets, see [docs/mounir/docker-compose-development.md](docs/mounir/docker-compose-development.md).

## Gitea and CI/CD Foundation

Gitea is provided as the internal Git, Actions and OCI package registry platform for the Kubernetes environment. The manifests are located in `k8s/devops/gitea/`.

Deploy Gitea:

```bash
kubectl apply -f k8s/namespaces.yaml
kubectl apply -f k8s/devops/gitea/gitea-pvc.yaml
kubectl apply -f k8s/devops/gitea/gitea-deployment.yaml
kubectl apply -f k8s/devops/gitea/gitea-service.yaml
kubectl apply -f k8s/devops/gitea/gitea-ingress.yaml
```

Verify:

```bash
kubectl get pods,svc,ingress,pvc -n gitea
```

Initialize Gitea once through the web installer. Add `127.0.0.1 gitea.local`
to `/etc/hosts`, open `http://gitea.local/`, keep SQLite3 and the prefilled
paths, and create the administrator account. Then create the repository (New
Repository, name `20261_group_07`, without auto-init) and push the project:

```bash
git remote add gitea http://gitea.local/<admin-user>/20261_group_07.git
git push gitea main
```

Make `gitea.local` resolvable inside the cluster. The container registry
derives its authentication endpoint from Gitea's ROOT_URL
(`http://gitea.local/`), so docker logins from CI fail on a fresh cluster
without this CoreDNS rewrite:

```bash
kubectl get cm coredns -n kube-system -o jsonpath='{.data.Corefile}' > /tmp/Corefile
grep -q 'rewrite name gitea.local' /tmp/Corefile || \
  sed -i 's/^    ready$/    ready\n    rewrite name gitea.local gitea-service.gitea.svc.cluster.local/' /tmp/Corefile
kubectl create cm coredns -n kube-system --from-file=Corefile=/tmp/Corefile --dry-run=client -o yaml | kubectl apply -f -
kubectl rollout restart deployment coredns -n kube-system
```

Deploy the Actions runner. The registration token comes from the Gitea UI
(Site Administration -> Actions -> Runners) or from the CLI:

```bash
RUNNER_TOKEN=$(kubectl exec -n gitea deploy/gitea-deployment -- \
  su git -c "gitea --config /data/gitea/conf/app.ini actions generate-runner-token" | tail -1)

kubectl create secret generic gitea-runner-secret \
  --from-literal=GITEA_RUNNER_REGISTRATION_TOKEN="$RUNNER_TOKEN" \
  -n gitea
kubectl apply -f k8s/devops/gitea/runner-pvc.yaml
kubectl apply -f k8s/devops/gitea/runner-deployment.yaml
kubectl logs -n gitea deployment/gitea-runner-deployment -c runner --tail=5
```

The log must contain `declare successfully`.

Create the four repository secrets for the build/deploy workflow (repository
Settings -> Actions -> Secrets). Gitea rejects secret names with the `GITEA_`
prefix, hence the neutral names:

| Secret | Value |
| --- | --- |
| `REGISTRY` | `gitea.local` |
| `REGISTRY_USER` | the Gitea admin username |
| `REGISTRY_TOKEN` | a personal access token with the `write:package` scope (Settings -> Applications) |
| `KUBECONFIG_B64` | see below |

`KUBECONFIG_B64` must point at the API server address that is stable and
reachable from inside the runner (docker-in-docker networks shadow the
`172.18.0.0/16` kind subnet, so node IPs do not work):

```bash
kind get kubeconfig --internal --name group7-cluster \
  | sed 's|https://group7-cluster-control-plane:6443|https://kubernetes.default.svc:443|' \
  | base64 -w0
```

CI/CD workflow files are stored in `.gitea/workflows/`.

Important workflows:

- `.gitea/workflows/validate.yaml` validates shell scripts and foundation manifests on push and pull request.
- `.gitea/workflows/build-deploy.yaml` runs on push, pull request and manual dispatch. It builds `desktop`, `user-sync`, `keycloak-debian13` and `postgres-debian13` for validation. On pushes to `main`, after a successful build, it logs in to the Gitea OCI registry, pushes the images and runs `kubectl apply --server-side -k ./k8s`.

Verify the full chain after the next push to `main`: the Actions tab shows the
`Build Push Deploy` run with the `validate`, `build-and-push` and `deploy`
jobs green, and the four images appear under the owner's Packages page with
the commit SHA and `latest` tags (Keycloak and PostgreSQL also keep their
version tags). The Kubernetes manifests still reference local image names for
the kind deployment, so the documented local setup keeps working.

See [docs/mounir/gitea-platform.md](docs/mounir/gitea-platform.md) and [docs/mounir/cicd-foundation.md](docs/mounir/cicd-foundation.md).

## Deployment Standards

All Kubernetes resources should follow these basic standards:

- Deployment name: `<app>-deployment`
- Service name: `<app>-service`, except established upstream service names such as `guacd`
- Required labels: `app`, `tier`, `project: group7`
- Services must select pods through stable labels.
- Internal communication must use Kubernetes Services and DNS names, not hard-coded pod IPs.
- New team services should start from `k8s/base/templates/deployment.yaml` and `k8s/base/templates/service.yaml`.

## Known Limitations

## Known Limitations

- The kind setup simulates a multi-node Kubernetes environment, but it does
  not provide a fully redundant Kubernetes control plane.

- The cluster uses kindnet as CNI. kindnet does not enforce Kubernetes
  `NetworkPolicy` resources, so the manifests document the intended
  isolation model and should be used with Calico or Cilium for enforcement.

- Guacamole and guacd use the official upstream Apache Guacamole images for
  stability. Migrating them to custom Debian 13 images is planned future work.

- MinIO runs as a single replica. PostgreSQL remains highly available through
  CloudNativePG, but WAL archiving and backup creation pause while MinIO is
  unavailable.

- Active Guacamole tunnel sessions are tied to the serving Guacamole replica.
  If it fails, users may need to reconnect.

- Full operation requires the documented secrets for authentication,
  Guacamole integration, Gitea Actions and registry access.

## Authors

Group 7
