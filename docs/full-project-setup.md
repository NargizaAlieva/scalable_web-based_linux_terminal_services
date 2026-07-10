# Full Project Setup and Test Guide

This guide performs a clean deployment of the complete Group 7 platform on a
local multi-node kind cluster.

The reference environment is Debian 13 amd64. On Windows, start Docker Desktop
with Linux containers. If you use PowerShell, run the PowerShell-specific
commands in this guide; do not run the Bash inline JSON patch commands from
PowerShell because quoting changes the JSON before it reaches `kubectl`.

## 1. Open the repository

```bash
cd /path/to/20261_group_07
```

## 2. Verify prerequisites

Docker must be running before kind can list, delete, or create clusters.

```bash
docker version
docker compose version
kubectl version --client
kind version
openssl version
```

If `docker version` cannot connect to the Docker API on Windows, start Docker
Desktop and wait until its Linux engine reports that it is running.

## 3. Delete the previous cluster

```bash
kind delete cluster --name group7-cluster
```

It is safe if kind reports that the cluster does not exist.

Confirm that it is gone:

```bash
kind get clusters
```

## 4. Create the clean multi-node cluster

```bash
kind create cluster --config infra/kind-cluster.yaml
kubectl cluster-info --context kind-group7-cluster
kubectl get nodes -o wide
```

Expected result:

- one control-plane node;
- three worker nodes;
- all four nodes become `Ready`.

## 5. Install required cluster components

### CloudNativePG

```bash
kubectl apply --server-side -f https://raw.githubusercontent.com/cloudnative-pg/cloudnative-pg/release-1.25/releases/cnpg-1.25.0.yaml

kubectl wait --for=condition=Available deployment/cnpg-controller-manager -n cnpg-system --timeout=180s
```

### NGINX Ingress Controller

#### Linux / Git Bash / macOS

```bash
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml

# The upstream manifest does not reliably pin the controller to the
# control-plane node, but only the control-plane has hostPort 80/443
# mapped (see infra/kind-cluster.yaml). Without this, the controller can
# be scheduled onto a worker node and keycloak.local/hello.local will
# accept TCP connections but return no HTTP response.
kubectl patch deployment ingress-nginx-controller -n ingress-nginx --type=merge -p '{"spec":{"template":{"spec":{"nodeSelector":{"kubernetes.io/os":"linux","ingress-ready":"true"}}}}}'

kubectl rollout status deployment/ingress-nginx-controller -n ingress-nginx --timeout=180s
```

Make the ingress controller highly available: one replica per node plus a
PodDisruptionBudget. All nodes carry the `ingress-ready=true` label via
`infra/kind-cluster.yaml`; if the cluster was created from an older config,
label the workers first:

```bash
kubectl label node group7-cluster-worker group7-cluster-worker2 group7-cluster-worker3 ingress-ready=true --overwrite

kubectl patch deployment ingress-nginx-controller -n ingress-nginx --patch-file k8s/ingress/ingress-ha-patch.yaml
kubectl apply -f k8s/ingress/ingress-nginx-pdb.yaml
kubectl rollout status deployment/ingress-nginx-controller -n ingress-nginx --timeout=180s

kubectl get pods -n ingress-nginx -o wide
kubectl get pdb -n ingress-nginx
```

Expected result: one controller pod is scheduled on every node, including
`group7-cluster-control-plane`, and
`kubectl get pdb -n ingress-nginx` shows `MIN AVAILABLE 2`.

#### Windows PowerShell

PowerShell must use patch files for JSON patches. Inline JSON such as
`-p '{"spec": ...}'` can lose quotation marks while PowerShell passes it to
`kubectl`.

```powershell
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml

$patch = @'
{"spec":{"template":{"spec":{"nodeSelector":{"kubernetes.io/os":"linux","ingress-ready":"true"}}}}}
'@

$patch | Set-Content "$env:TEMP\ingress-nodeselector-patch.json" -Encoding ascii
kubectl patch deployment ingress-nginx-controller -n ingress-nginx --type=merge --patch-file "$env:TEMP\ingress-nodeselector-patch.json"
Remove-Item "$env:TEMP\ingress-nodeselector-patch.json"

kubectl rollout status deployment/ingress-nginx-controller -n ingress-nginx --timeout=180s
```

Then apply the high-availability ingress patch and PodDisruptionBudget:

```powershell
kubectl label node group7-cluster-worker group7-cluster-worker2 group7-cluster-worker3 ingress-ready=true --overwrite

kubectl patch deployment ingress-nginx-controller -n ingress-nginx --patch-file k8s/ingress/ingress-ha-patch.yaml
kubectl apply -f k8s/ingress/ingress-nginx-pdb.yaml
kubectl rollout status deployment/ingress-nginx-controller -n ingress-nginx --timeout=180s

kubectl get pods -n ingress-nginx -o wide
kubectl get pdb -n ingress-nginx
```

### Metrics Server

Metrics Server is required by the HorizontalPodAutoscalers.

#### Linux / Git Bash / macOS

```bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

kubectl patch deployment metrics-server -n kube-system --type=json -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'

kubectl rollout status deployment/metrics-server -n kube-system --timeout=180s
```

#### Windows PowerShell

PowerShell must use a patch file for the Metrics Server JSON patch:

```powershell
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

$patch = @'
[
  {
    "op": "add",
    "path": "/spec/template/spec/containers/0/args/-",
    "value": "--kubelet-insecure-tls"
  }
]
'@

$patch | Set-Content "$env:TEMP\metrics-server-patch.json" -Encoding ascii
kubectl patch deployment metrics-server -n kube-system --type=json --patch-file "$env:TEMP\metrics-server-patch.json"
Remove-Item "$env:TEMP\metrics-server-patch.json"

kubectl rollout status deployment/metrics-server -n kube-system --timeout=180s
```

## 6. Build and load local images

Build the locally developed images used by the production Kustomization,
plus the Debian 13 based Keycloak and PostgreSQL images. Keycloak and
PostgreSQL are built from their official upstream distributions (Keycloak's
GitHub release tarball, Debian's `postgresql` package) instead of the
upstream containers, per the assignment's requirement to build custom
images on Debian 13. MinIO intentionally keeps the official `minio/minio`
image, since it is not a mandatory Debian 13 component for this topic.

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

Verify that kind contains the images:

```bash
docker exec group7-cluster-control-plane crictl images
```

## 7. Create namespaces and project Secrets

Create the required Kubernetes namespaces:

```bash
kubectl apply -f k8s/namespaces.yaml
```

### Linux / Git Bash / macOS

Run the secret configuration script:

```bash
bash scripts/setup/configure-secrets.sh
```

### Windows PowerShell

When using PowerShell, kubectl may work correctly in PowerShell but not inside bash, because the bash environment may not see the same Kubernetes context.

To avoid this, first export the active kubeconfig to a project-local file.
Use `Out-File -Encoding ascii`: in Windows PowerShell 5.1 a plain `>` writes
UTF-16, which kubectl inside WSL cannot parse:

```powershell
kubectl config view --raw | Out-File .kind-kubeconfig -Encoding ascii
```
Verify that the exported kubeconfig points to the correct Kind cluster:

```powershell
kubectl --kubeconfig .kind-kubeconfig config current-context
```

Expected output: `kind-group7-cluster`

Then run the secret configuration script from PowerShell using the exported kubeconfig:

```powershell
# Forward slashes survive the PowerShell -> WSL boundary; backslashes are
# stripped by WSL and wslpath receives a broken path like C:NargizaHof...
$winPath = (Get-Location).Path -replace '\\','/'
$repoWsl = (wsl wslpath -a "$winPath").Trim()
wsl bash -lc "cd '$repoWsl' && export KUBECONFIG='$repoWsl/.kind-kubeconfig' && bash scripts/setup/configure-secrets.sh"
```

Run this from the repository root. The explicit `wsl` prefix matters: a bare
`bash` can resolve to Git Bash, which has no `/mnt/c/...` paths.

The script:

- preserves existing Secret values when rerun;
- generates missing passwords;
- synchronizes the PostgreSQL password across CNPG, Keycloak and Guacamole;
- synchronizes the OIDC client secret across Keycloak and Guacamole;
- does not print generated values.

Confirm that the required Secrets exist:

```bash
kubectl get secrets -n db
kubectl get secrets -n auth
kubectl get secrets -n backend
```

Retrieve the Keycloak admin password when you need to log in to the admin
console (the script never prints it, so this is the only way to read it back):

### Linux / Git Bash / macOS

```bash
kubectl get secret keycloak-secret -n auth -o jsonpath='{.data.KEYCLOAK_ADMIN_PASSWORD}' | base64 -d
```

### Windows PowerShell

```powershell
[System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String((kubectl get secret keycloak-secret -n auth -o jsonpath="{.data.KEYCLOAK_ADMIN_PASSWORD}")))
```

## 8. TLS certificates

Generate the TLS certificate for the in-cluster MinIO backup store. This step
is required before deploying: the MinIO deployment mounts the resulting
`minio-tls` Secret and will not start without it, and PostgreSQL verifies the
certificate when it ships WAL archives and backups.

Optionally also generate self-signed development certificates if you want the
local ingresses to serve HTTPS as well as HTTP.

### Linux / Git Bash / macOS

```bash
# Required: MinIO backup store certificate
bash scripts/setup/generate-minio-tls.sh

# Optional: ingress certificates for keycloak.local and hello.local
bash scripts/setup/generate-guacamole-tls.sh
bash scripts/setup/generate-keycloak-tls.sh
```

### Windows PowerShell

Run the scripts through WSL with the exported kubeconfig from section 7
(`.kind-kubeconfig` must already exist). WSL is required here: under Git Bash
the ingress certificate scripts fail because Git Bash rewrites the OpenSSL
`-subj` argument into a Windows path.

```powershell
$winPath = (Get-Location).Path -replace '\\','/'
$repoWsl = (wsl wslpath -a "$winPath").Trim()

# Required: MinIO backup store certificate
wsl bash -lc "cd '$repoWsl' && export KUBECONFIG='$repoWsl/.kind-kubeconfig' && bash scripts/setup/generate-minio-tls.sh"

# Optional: ingress certificates for keycloak.local and hello.local
wsl bash -lc "cd '$repoWsl' && export KUBECONFIG='$repoWsl/.kind-kubeconfig' && bash scripts/setup/generate-guacamole-tls.sh"
wsl bash -lc "cd '$repoWsl' && export KUBECONFIG='$repoWsl/.kind-kubeconfig' && bash scripts/setup/generate-keycloak-tls.sh"
```

These certificates are for local kind development only. The scripts generate
4096-bit RSA keys, SHA-256 signatures, Subject Alternative Names, and server
authentication key usage. Browsers will still show a certificate warning
because the certificates are self-signed. The HTTP routes keep working because
both ingresses set `nginx.ingress.kubernetes.io/ssl-redirect: "false"`.

## 9. Deploy production resources

Use the production Kustomization. Do not recursively apply the entire `k8s/`
directory because it also contains examples, archived files and templates.

```bash
kubectl apply --server-side -k k8s
```

Immediately wait for the MinIO bucket initialization Job:

```bash
kubectl wait --for=condition=complete job/minio-init -n db --timeout=180s

kubectl logs -n db job/minio-init
```

Expected log:

```text
Bucket cnpg-backup ready.
```

## 10. Wait for PostgreSQL

```bash
kubectl wait --for=condition=Ready cluster/postgres-cluster -n db --timeout=300s

kubectl get cluster postgres-cluster -n db
kubectl get pods -n db -o wide
```

Expected result:

- three PostgreSQL instances;
- three Ready instances;
- one current primary.

Sync the PostgreSQL CA certificate into the auth namespace. Keycloak connects
to PostgreSQL with `sslmode=verify-full` and its pods wait in
`ContainerCreating` until this Secret exists.

Linux / Git Bash / macOS:

```bash
bash scripts/setup/sync-postgres-ca.sh
```

Windows PowerShell (uses `.kind-kubeconfig` from section 7):

```powershell
$winPath = (Get-Location).Path -replace '\\','/'
$repoWsl = (wsl wslpath -a "$winPath").Trim()
wsl bash -lc "cd '$repoWsl' && export KUBECONFIG='$repoWsl/.kind-kubeconfig' && bash scripts/setup/sync-postgres-ca.sh"
```

Enable the immediate and daily backup only after MinIO and PostgreSQL are
ready:

```bash
kubectl apply -f k8s/db/postgres/cnpg-scheduled-backup.yaml
kubectl get scheduledbackup -n db
kubectl get backup -n db
```

## 11. Initialize the Guacamole database

### Linux / Git Bash / macOS

```bash
bash scripts/setup/init-guacamole-db.sh
```

### Windows PowerShell

```powershell
kubectl config view --raw | Out-File .kind-kubeconfig -Encoding ascii

# Forward slashes survive the PowerShell -> WSL boundary; backslashes are
# stripped by WSL and wslpath receives a broken path like C:NargizaHof...
$winPath = (Get-Location).Path -replace '\\','/'
$repoWsl = (wsl wslpath -a "$winPath").Trim()
wsl bash -lc "cd '$repoWsl' && export KUBECONFIG='$repoWsl/.kind-kubeconfig' && bash scripts/setup/init-guacamole-db.sh"
```

Run this from the repository root. The explicit `wsl` prefix matters: a bare
`bash` can resolve to Git Bash, which has no `/mnt/c/...` paths.

The script discovers the current primary, loads the upstream schema only when
it is absent, and reapplies the idempotent project setup.

Restart dependent workloads once after first initialization:

```bash
kubectl rollout restart deployment/guacamole-deployment -n backend
kubectl rollout restart deployment/user-sync -n auth

kubectl rollout status deployment/guacamole-deployment -n backend --timeout=300s

kubectl rollout status deployment/user-sync -n auth --timeout=300s
```

## 12. Wait for all application workloads

```bash
kubectl rollout status deployment/keycloak-deployment -n auth --timeout=300s
kubectl rollout status deployment/guacd-deployment -n backend --timeout=300s
kubectl rollout status deployment/desktop-deployment -n backend --timeout=300s
kubectl rollout status deployment/nfs-provisioner -n backend --timeout=300s
kubectl rollout status deployment/gitea-deployment -n gitea --timeout=300s

kubectl get pods -A
kubectl get pvc -A
kubectl get ingress -A
kubectl get hpa -A
```

All project pods should be `Running` and Ready. Completed Jobs are expected to
show `Completed`.

## 13. Configure local host names

Add these entries to the machine from which the browser will be used:

```text
127.0.0.1 hello.local
127.0.0.1 keycloak.local
127.0.0.1 gitea.local
```

Linux:

```bash
sudo nano /etc/hosts
```

Windows: open PowerShell as Administrator and edit:

```text
C:\Windows\System32\drivers\etc\hosts
```

Verify routing:

```bash
curl -I http://hello.local/guacamole/
curl -I http://keycloak.local/auth/
curl -I http://gitea.local/

# Optional, if local TLS certificates were generated:
curl -k -I https://hello.local/guacamole/
curl -k -I https://keycloak.local/auth/
```

## 14. Verify authentication and the desktop

Check that user synchronization completed. The `user-sync` service reads the
Keycloak users on a ~30-second loop and creates the matching Linux accounts
in every desktop pod, so a freshly created user can log in to Guacamole
immediately but gets a working desktop session only after the next sync pass
(up to half a minute):

```bash
kubectl logs -n auth deployment/user-sync --tail=100

DESKTOP_POD="$(kubectl get pod -n backend -l app=desktop \
  -o jsonpath='{.items[0].metadata.name}')"

kubectl exec -n backend "$DESKTOP_POD" -- id testuser
```

Open:

```text
http://hello.local/guacamole/
```

Use the Keycloak development account:

```text
Username: testuser
Password: test123
```

Expected flow:

1. Guacamole redirects to Keycloak.
2. Keycloak authenticates `testuser`.
3. The `all-users` claim grants access to `XFCE Desktop`.
4. Guacamole connects to xrdp using the synchronized Linux account.
5. A complete XFCE desktop opens in the browser.

The Linux/RDP password is handled by the project configuration and is not typed
into the browser.

## 15. Run non-destructive validation first

```bash
bash scripts/smoke-test.sh
bash scripts/dns-test.sh

SKIP_DESTRUCTIVE_TESTS=true bash tests/auth/test-auth.sh
SKIP_DESTRUCTIVE_TESTS=true bash tests/db/test-db.sh
```

Then run the component integration tests:

```bash
bash tests/desktop/test-desktop.sh
bash tests/guacamole/test-guacamole.sh
```

These component tests may restart or delete application pods as part of their
self-healing checks.

## 16. Run HA/failover tests

Run these only after the normal login and desktop test succeeds:

```bash
bash tests/auth/test-auth.sh
bash tests/db/test-db.sh
bash scripts/cluster-test.sh
```

These tests intentionally delete Keycloak/PostgreSQL/application pods and wait
for Kubernetes or CloudNativePG to recover them. Use only on this disposable
local test cluster.

Afterward:

```bash
kubectl get cluster postgres-cluster -n db
kubectl get pods -A
kubectl get backup -n db
```

## 17. Optional database recovery test

First wait until at least one backup has status `completed`:

```bash
kubectl get backup -n db
```

Then follow:

```text
docs/nargiza/db/recovery.md
```

The recovery test creates a separate `postgres-recovery` cluster and does not
overwrite the running database.

## 18. Gitea: repository hosting, Actions and OCI registry

This step is required by the assignment (Gitea must host the repository,
automate build and rollout through Actions, and serve the OCI images). The
base deployment starts Gitea; everything below happens once per cluster.

### 18.1 Initialize Gitea and push the repository

1. Open `http://gitea.local/` (requires the hosts entry from section 13).
2. Keep SQLite3 and the prefilled paths, create the administrator account.
3. Create the repository `20261_group_07` (New Repository, no auto-init).
4. Push the project:

```bash
git remote add gitea http://gitea.local/<admin-user>/20261_group_07.git
git push gitea main
```

### 18.2 Make gitea.local resolvable inside the cluster

The container registry derives its authentication endpoint from Gitea's
ROOT_URL (`http://gitea.local/`); without this rewrite, docker login inside
the CI jobs cannot resolve it and the push job fails:

```bash
kubectl get cm coredns -n kube-system -o jsonpath='{.data.Corefile}' > /tmp/Corefile
grep -q 'rewrite name gitea.local' /tmp/Corefile || \
  sed -i 's/^    ready$/    ready\n    rewrite name gitea.local gitea-service.gitea.svc.cluster.local/' /tmp/Corefile
kubectl create cm coredns -n kube-system --from-file=Corefile=/tmp/Corefile --dry-run=client -o yaml | kubectl apply -f -
kubectl rollout restart deployment coredns -n kube-system
```

### 18.3 Deploy the Actions runner

Generate a registration token in the UI (Site Administration -> Actions ->
Runners) or through the CLI, then deploy:

```bash
RUNNER_TOKEN=$(kubectl exec -n gitea deploy/gitea-deployment -- \
  su git -c "gitea --config /data/gitea/conf/app.ini actions generate-runner-token" | tail -1)

kubectl create secret generic gitea-runner-secret \
  --namespace gitea \
  --from-literal=GITEA_RUNNER_REGISTRATION_TOKEN="$RUNNER_TOKEN"

kubectl apply -f k8s/devops/gitea/runner-pvc.yaml
kubectl apply -f k8s/devops/gitea/runner-deployment.yaml

kubectl rollout status deployment/gitea-runner-deployment \
  -n gitea \
  --timeout=300s

kubectl logs -n gitea deployment/gitea-runner-deployment -c runner --tail=5
```

The log must contain `declare successfully`.

### 18.4 Create the workflow secrets

Repository Settings -> Actions -> Secrets. Gitea rejects secret names with
the `GITEA_` prefix, hence the neutral names:

- `REGISTRY` = `gitea.local`
- `REGISTRY_USER` = the Gitea admin username
- `REGISTRY_TOKEN` = a personal access token with the `write:package` scope
  (Settings -> Applications -> Generate New Token)
- `KUBECONFIG_B64` = output of the command below. It must use the in-cluster
  API server address: docker-in-docker job networks shadow the
  `172.18.0.0/16` kind subnet, so node IPs are not reachable from CI jobs:

```bash
kind get kubeconfig --internal --name group7-cluster \
  | sed 's|https://group7-cluster-control-plane:6443|https://kubernetes.default.svc:443|' \
  | base64 -w0
```

### 18.5 Verify the pipeline

Push any commit to `main` (an empty commit works: `git commit --allow-empty
-m "ci: trigger pipeline"` and push to the gitea remote). In the repository's
Actions tab the `Build Push Deploy` run must finish with the `validate`,
`build-and-push` and `deploy` jobs green, and the owner's Packages page must
list the `desktop`, `user-sync`, `keycloak-debian13` and `postgres-debian13`
container images.

## 19. Troubleshooting

### Docker API is unavailable

```text
failed to connect to the docker API
```

Start Docker Desktop/Linux Docker Engine before using kind.

### Cluster DNS broken after a Docker Desktop / host restart

Symptom: pods run and services respond when addressed by ClusterIP, but name
lookups fail inside pods — e.g. `tests/desktop/test-desktop.sh` reports
`desktop-service:3389 not reachable via cluster DNS`, or `user-sync` cannot
reach `postgres-cluster-rw.db.svc.cluster.local`. Cause: after the Docker/WSL
VM restarts, kind nodes can keep stale DNS/conntrack state pointing at the old
CoreDNS pod IPs. Fix:

```bash
kubectl rollout restart deployment coredns -n kube-system
kubectl rollout restart daemonset kube-proxy -n kube-system
```

See also `docs/zhanetta/troubleshooting.md`.

### Local image cannot be pulled

```bash
kind load docker-image desktop:1.0 --name group7-cluster
kind load docker-image user-sync:1.0 --name group7-cluster
kind load docker-image keycloak-debian13:26.6.3 --name group7-cluster
kind load docker-image postgres-debian13:17.2 --name group7-cluster
kubectl delete pod -n backend -l app=desktop
kubectl delete pod -n auth -l app=user-sync
kubectl delete pod -n auth -l app=keycloak
kubectl delete pod -n db -l cnpg.io/cluster=postgres-cluster
```

### Guacamole reports database errors

```bash
bash scripts/setup/init-guacamole-db.sh
kubectl rollout restart deployment/guacamole-deployment -n backend
kubectl logs -n backend deployment/guacamole-deployment --tail=200
```


### OIDC redirects fail

Verify:

- `hello.local` and `keycloak.local` exist in the hosts file;
- the Keycloak realm was created from the current export;
- this is a fresh PostgreSQL volume;
- Keycloak and Guacamole use the same generated OIDC Secret.

```bash
kubectl get pods -n auth
kubectl logs -n auth deployment/keycloak-deployment --tail=200
kubectl logs -n backend deployment/guacamole-deployment --tail=200
```

### user-sync rollout times out

If this command times out:

```bash
kubectl rollout status deployment/user-sync -n auth --timeout=300s
```

Check the logs:

```bash
kubectl logs -n auth deployment/user-sync --tail=100
kubectl logs -n auth deployment/keycloak-deployment --tail=100
```

If `user-sync` prints `Failed to get token` and Keycloak logs show
`invalid_user_credentials` for username `admin`, the live Keycloak database and
the current `keycloak-secret` do not agree on the admin password. For a local
kind test cluster, the safest recovery is to recreate the cluster and rerun
this guide from the beginning so `configure-secrets.sh` runs before Keycloak
starts for the first time:

```bash
kind delete cluster --name group7-cluster
kind create cluster --config infra/kind-cluster.yaml
```

Do not keep waiting on the `user-sync` rollout until the Keycloak admin
credential mismatch is fixed.

### HPA metrics show `<unknown>`

```bash
kubectl get deployment metrics-server -n kube-system
kubectl top pods -A
```

### NetworkPolicy blocks PostgreSQL

```bash
kubectl get networkpolicy -n db
kubectl logs -n cnpg-system deployment/cnpg-controller-manager --tail=200
kubectl get cluster postgres-cluster -n db
```

## 20. Final cleanup

Delete the disposable test cluster:

```bash
kind delete cluster --name group7-cluster
```

Docker images can be removed separately if desired; deleting the kind cluster
does not remove images from the host Docker engine.
