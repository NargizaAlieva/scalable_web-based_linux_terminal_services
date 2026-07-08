# Final Validation Evidence

This file is the final checklist for the last validation run before submission.
It is meant to collect evidence, not to introduce new features.

## Validation Run

- Validation date: `TODO: YYYY-MM-DD`
- Validator: `TODO: name`
- Repository branch/commit: `TODO: branch and commit hash`
- Environment used: `TODO: Debian 13 amd64 / macOS / Windows with Docker Desktop`
- Docker version: `TODO`
- kubectl version: `TODO`
- kind version: `TODO`

Reference environment for grading:

- Debian 13 amd64
- Docker Engine from docker.com
- kind
- kubectl
- local kind cluster from `infra/kind-cluster.yaml`

Local host entries required for browser tests:

```text
127.0.0.1 hello.local keycloak.local gitea.local
```

## Final Submission Checklist

- [ ] README reviewed
- [ ] AI usage documented
- [ ] Docker Compose tested
- [ ] Kubernetes deployment tested
- [ ] Guacamole access tested
- [ ] Keycloak access tested
- [ ] XFCE desktop session tested
- [ ] Gitea access tested
- [ ] validation scripts executed
- [ ] screenshots collected
- [ ] placeholder text checked
- [ ] final push completed

## Clean Deployment Commands

Run these commands from the repository root.

### 1. Verify Tools

```bash
docker version
docker compose version
kubectl version --client
kind version
```

Expected result:

- Docker client and server are available.
- Docker Compose is available.
- kubectl prints a client version.
- kind prints a version.

Actual result:

- TODO

### 2. Create Or Verify Cluster

Use a clean cluster for the final full validation run when time allows:

```bash
kind create cluster --config infra/kind-cluster.yaml
kubectl get nodes -o wide
```

Expected result:

- one control-plane node
- three worker nodes
- all nodes are `Ready`

Actual result:

- TODO

### 3. Install Required Cluster Components

```bash
kubectl apply --server-side -f https://raw.githubusercontent.com/cloudnative-pg/cloudnative-pg/release-1.25/releases/cnpg-1.25.0.yaml
kubectl wait --for=condition=Available deployment/cnpg-controller-manager -n cnpg-system --timeout=180s

kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml
kubectl patch deployment ingress-nginx-controller -n ingress-nginx --type=merge \
  -p '{"spec":{"template":{"spec":{"nodeSelector":{"kubernetes.io/os":"linux","ingress-ready":"true"}}}}}'
kubectl rollout status deployment/ingress-nginx-controller -n ingress-nginx --timeout=180s

kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
kubectl patch deployment metrics-server -n kube-system --type=json \
  -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
kubectl rollout status deployment/metrics-server -n kube-system --timeout=180s
```

Expected result:

- CloudNativePG controller is available.
- NGINX Ingress Controller rollout completes.
- Metrics Server rollout completes.

Actual result:

- TODO

### 4. Build And Load Local Images

```bash
docker build -t desktop:1.0 backend/desktop
docker build -t user-sync:1.0 backend/user-sync
docker build -t keycloak-debian13:26.6.3 backend/keycloak
docker build -t postgres-debian13:17.2 backend/postgres

kind load docker-image desktop:1.0 --name group7-cluster
kind load docker-image user-sync:1.0 --name group7-cluster
kind load docker-image keycloak-debian13:26.6.3 --name group7-cluster
kind load docker-image postgres-debian13:17.2 --name group7-cluster
```

Expected result:

- all four images build successfully
- kind can start pods without `ImagePullBackOff`

Actual result:

- TODO

### 5. Deploy Project Resources

```bash
kubectl apply -f k8s/namespaces.yaml
bash scripts/setup/configure-secrets.sh
kubectl apply --server-side -k ./k8s

kubectl wait --for=condition=complete job/minio-init -n db --timeout=180s
kubectl wait --for=condition=Ready cluster/postgres-cluster -n db --timeout=300s
kubectl apply -f k8s/db/postgres/cnpg-scheduled-backup.yaml

bash scripts/setup/init-guacamole-db.sh
kubectl get pods -A
kubectl get svc -A
kubectl get ingress -A
kubectl get hpa -A
kubectl get pvc -A
```

Expected result:

- project namespaces exist
- project Secrets are created without printing secret values
- Kustomize deployment applies successfully
- PostgreSQL cluster is healthy with three ready instances
- Guacamole database initialization completes
- project pods are running or jobs are completed
- Services, Ingresses, HPAs and PVCs are visible

Actual result:

- TODO

## Validation Script Results

Update this table after the final run. Do not mark a command as passed unless it was actually run.

| Command | Result | Note |
| --- | --- | --- |
| `bash -n scripts/smoke-test.sh scripts/dns-test.sh scripts/cluster-test.sh` | Passed | shell syntax check completed |
| `docker compose -f docker-compose.yml config --quiet` | Passed | Compose file rendered without errors |
| `kubectl kustomize ./k8s` | Passed | rendered successfully to `/tmp/group7-kustomize-validation.yaml` |
| `kubectl get nodes` | Failed | kubeconfig context `kind-group7-cluster` pointed to `127.0.0.1:59828`, but the API server connection was refused |
| `kubectl get pods -A` | Not run yet | cluster connection unavailable after `kubectl get nodes` failed |
| `kubectl get ingress -A` | Not run yet | cluster connection unavailable after `kubectl get nodes` failed |
| `kubectl get hpa -A` | Not run yet | cluster connection unavailable after `kubectl get nodes` failed |
| `kubectl get pvc -A` | Not run yet | cluster connection unavailable after `kubectl get nodes` failed |
| `./scripts/smoke-test.sh` | Not run yet | final live run |
| `./scripts/dns-test.sh` | Not run yet | final live run |
| `./scripts/cluster-test.sh` | Not run yet | changes test deployment state |
| `bash scripts/auth-test.sh` | Not run yet | final live run |
| `bash scripts/db-test.sh` | Not run yet | may delete PostgreSQL primary unless `SKIP_DESTRUCTIVE_TESTS=true` |
| `bash tests/desktop/test-desktop.sh` | Not run yet | deletes one desktop pod |
| `bash tests/guacamole/test-guacamole.sh` | Not run yet | deletes one Guacamole pod |

## Browser Checks

| Check | Expected result | Actual result |
| --- | --- | --- |
| `http://hello.local/guacamole/` | Guacamole opens and redirects to Keycloak when login is required | TODO |
| `http://keycloak.local/auth/` | Keycloak is reachable | TODO |
| Keycloak login | user can log in with test credentials | TODO |
| Guacamole connection list | `XFCE Desktop` connection is visible | TODO |
| XFCE desktop session | desktop opens in the browser through xrdp | TODO |
| `http://gitea.local/` | Gitea web UI is reachable | TODO |
| Gitea Actions page | workflows are visible after repository import/push | TODO |

## Docker Compose Validation

```bash
cp .env.example .env
docker compose -f docker-compose.yml config --quiet
docker compose up -d --build
docker compose ps
```

Expected result:

- Compose file is valid.
- PostgreSQL, Keycloak, guacd, desktop and Guacamole containers start.
- Guacamole is reachable at `http://localhost:8080/guacamole/`.
- Keycloak is reachable at `http://localhost:8081/`.

Actual result:

- TODO

## Screenshots And Evidence Checklist

Capture the final evidence after the last clean validation run:

- [ ] `kubectl get nodes -o wide`
- [ ] `kubectl get pods -A`
- [ ] `kubectl get cluster postgres-cluster -n db`
- [ ] `kubectl get ingress -A`
- [ ] `kubectl get hpa -A`
- [ ] `kubectl get pvc -A`
- [ ] output of `./scripts/smoke-test.sh`
- [ ] output of `./scripts/dns-test.sh`
- [ ] output of `./scripts/cluster-test.sh`
- [ ] Keycloak login page
- [ ] Guacamole after successful login
- [ ] running XFCE desktop session in browser
- [ ] Gitea web UI
- [ ] Gitea Actions workflow list
- [ ] Gitea Actions run or runner evidence, if the runner is configured
- [ ] Docker Compose `docker compose ps`

## Known Limitations

- kind is not a real production HA cluster. It is a local multi-node Kubernetes test environment and does not provide production-grade control-plane redundancy.
- The Gitea runner token must be configured manually in the Gitea UI before the runner can register.
- The CI/CD registry rollout may still require image reference alignment because the Kubernetes manifests currently use local kind image names.
- Local hosts entries are required for `hello.local`, `keycloak.local` and `gitea.local`.
- OIDC depends on the correct Keycloak realm, client secret and redirect URI. If any of these values do not match, Guacamole login can fail even when the pods are running.

## Remaining Manual Checks Before Submission

- Run one clean deployment from the documented setup steps.
- Verify browser login through Keycloak and Guacamole.
- Verify that a real XFCE desktop session opens.
- Verify Gitea access and collect Actions evidence.
- Collect screenshots and paste final results into this file.
- Check that no `TODO` or placeholder evidence remains in the final submitted version unless it is clearly marked as not run.
