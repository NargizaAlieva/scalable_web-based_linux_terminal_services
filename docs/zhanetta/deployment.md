# Deployment Instruction

## Overview

This document describes how to deploy the desktop backend into the Kubernetes cluster.


The desktop backend provides containerized Linux desktop environments (Debian 13 + XFCE + xrdp) that are accessed through Apache Guacamole via a web browser.

---

## Components

The desktop backend consists of:

- Custom Docker image (Debian 13 + XFCE + xrdp)
- NFS provisioner (backs the `nfs` StorageClass used for `/home` persistence)
- PersistentVolumeClaim (`desktop-home-pvc`, ReadWriteMany, mounted at `/home`)
- Kubernetes Deployment (3 replicas minimum)
- Kubernetes Service (ClusterIP on port 3389)
- Horizontal Pod Autoscaler (HPA)
- Kubernetes Secret (desktop credentials)
- NetworkPolicy (restricts RDP ingress to guacd)

---

## Namespace Usage

The desktop backend is deployed in the dedicated namespace:

- backend → desktop container

```bash
kubectl get namespace backend
```

This ensures logical separation from other system components such as ingress, authentication, and database services.

---

## Deployment Concept

The desktop backend is deployed using:

- **Deployment** — manages container lifecycle and replicas
- **Service** — provides internal network access inside the cluster

The Deployment ensures that the desktop container is running, while the Service allows other components (such as Guacamole) to connect to it.

---

## Files

### Docker image source

- `backend/desktop/Dockerfile` — image definition
- `backend/desktop/entrypoint.sh` — container startup script (starts xrdp-sesman and xrdp; D-Bus is started automatically by `startxfce4`, not by this script)
- `backend/desktop/create-user.sh` — PAM script intended for dynamic Linux user creation (see "Dynamic User Provisioning" below for its actual limitation)
- `backend/desktop/xrdp-sesman` — PAM configuration for xrdp session manager

### Kubernetes manifests

- `k8s/backend/desktop/nfs-server.yaml` — NFS provisioner Deployment/Service/RBAC and the `nfs` StorageClass
- `k8s/backend/desktop/user-home-pvc.yaml` — `desktop-home-pvc` (ReadWriteMany, backed by the `nfs` StorageClass)
- `k8s/backend/desktop/deployment.yaml` — Deployment with 3 replicas, health probes, resource limits
- `k8s/backend/desktop/service.yaml` — ClusterIP Service on port 3389
- `k8s/backend/desktop/desktop-hpa.yaml` — HPA (min 3, max 5 replicas)
- `k8s/backend/desktop/desktop-secret.yaml` — Secret for desktop user password
- `k8s/backend/desktop/desktop-pdb.yaml` — PodDisruptionBudget (minAvailable: 2)
- `k8s/backend/desktop/desktop-networkpolicy.yaml` — NetworkPolicy for the desktop pods

---

## Deployment Steps

### Step 1 — Build the Docker image

```bash
docker build -t desktop:1.0 backend/desktop/
```

### Step 2 — Load the image into the kind cluster

```bash
kind load docker-image desktop:1.0 --name group7-cluster
```

### Step 3 — Apply the NFS provisioner and the PVC

The Deployment mounts `/home` from `desktop-home-pvc`, which is backed by the `nfs` StorageClass. Both must exist before the Deployment is applied, otherwise the desktop pods stay in `Pending`.

```bash
kubectl apply -f k8s/backend/desktop/nfs-server.yaml
kubectl apply -f k8s/backend/desktop/user-home-pvc.yaml
```

Wait until the PVC is bound:

```bash
kubectl get pvc desktop-home-pvc -n backend
```

Expected result: `STATUS` is `Bound`.

### Step 4 — Apply the Secret

`desktop-secret.yaml` ships with a placeholder value. Replace it before applying, e.g.:

```bash
kubectl create secret generic desktop-secret -n backend \
  --from-literal=DESKTOP_PASSWORD=<your-password> \
  --dry-run=client -o yaml | kubectl apply -f -
```

Or apply the file as-is for local/throwaway clusters:

```bash
kubectl apply -f k8s/backend/desktop/desktop-secret.yaml
```

### Step 5 — Apply the Deployment, Service, PDB and NetworkPolicy

```bash
kubectl apply -f k8s/backend/desktop/deployment.yaml
kubectl apply -f k8s/backend/desktop/service.yaml
kubectl apply -f k8s/backend/desktop/desktop-pdb.yaml
kubectl apply -f k8s/backend/desktop/desktop-networkpolicy.yaml
```

### Step 6 — Apply the HPA

The HPA scales on CPU utilization, which requires the Kubernetes Metrics Server. A stock `kind` cluster does not ship one — without it, `kubectl get hpa` will show `TARGETS: <unknown>` and the HPA will never scale.

```bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
kubectl patch deployment metrics-server -n kube-system --type=json \
  -p '[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
kubectl rollout status deployment metrics-server -n kube-system
```

`--kubelet-insecure-tls` is needed because `kind` nodes use self-signed kubelet certificates; it is not required on a cluster with properly signed kubelet certs.

```bash
kubectl apply -f k8s/backend/desktop/desktop-hpa.yaml
```

### Step 7 — Verify deployment

```bash
kubectl get pods -n backend -l app=desktop -o wide
kubectl get svc -n backend
kubectl get hpa -n backend
```

Expected result:
- 3 pods in `Running` state, each on a different worker node
- `desktop-service` visible on port 3389
- HPA showing `MINPODS: 3`, `MAXPODS: 5`

---

## Resource Configuration

Each desktop container is configured with the following CPU and memory limits:

```yaml
requests:
  cpu: "500m"
  memory: "512Mi"
limits:
  cpu: "1000m"
  memory: "1Gi"
```

---

## Health Checks

The deployment includes two exec-based health probes that check whether the `xrdp-sesman` process is running (`pgrep -x xrdp-sesman`):

- `readinessProbe` — ensures traffic is only sent to pods where the session manager is up
- `livenessProbe` — automatically restarts the pod if `xrdp-sesman` has crashed

A TCP check on port 3389 alone is not enough: `xrdp` can keep the port open even after `xrdp-sesman` has died, which would silently break all new logins without the probes noticing.

Startup ordering is handled in `entrypoint.sh`: instead of a fixed delay, it waits (up to 30 seconds) until `xrdp-sesman` is running and has created its control socket (`/run/xrdp/sockdir/sesman.socket` — xrdp 0.10 on Debian 13 uses a unix socket instead of the legacy TCP port 3350) before starting `xrdp`, and exits with an error otherwise so Kubernetes restarts the pod. The sesman log is also streamed to stdout, so session events (logins, session start/end, PAM errors) are visible via `kubectl logs`.

Both probes set `timeoutSeconds: 5` (instead of the Kubernetes default of 1 second). Under heavy node CPU contention — e.g. right after the HPA scales multiple deployments at once — even a trivial command like `pgrep` can take longer than 1 second to fork/exec, which previously caused false-positive probe failures (`command timed out: "pgrep -x xrdp-sesman" timed out after 1s`) and unnecessary pod restarts even though `xrdp-sesman` was actually healthy. The liveness `failureThreshold` was also raised from 3 to 5 for the same reason, so a couple of slow checks during a load spike don't trigger an unnecessary restart.

---

## Security Configuration

The desktop container must run as root: `xrdp-sesman` authenticates users via PAM and switches (setuid) to the per-user session account, and the `user-sync` component provisions Linux accounts with `useradd` inside the running pods. `runAsNonRoot` is therefore not possible for this workload. Instead, the deployment applies:

- **seccomp** — the pod runs with the `RuntimeDefault` seccomp profile, which filters dangerous syscalls. This is the same profile Docker applies by default, under which the image was validated locally.
- **Dropped capabilities** — `NET_RAW` is dropped at container level; a user desktop has no legitimate need to craft raw packets or sniff network traffic.
- **NetworkPolicy** (`desktop-netpol`) — RDP ingress on port 3389 is only allowed from `guacd` (the production access path) and from desktop pods themselves (used by the automated in-cluster connectivity test). All other pods are blocked. Egress is left open because user desktop sessions may need outbound access; the NFS `/home` mount and the `kubectl exec` based user provisioning go through the kubelet, not the pod network, and are unaffected.
- **Isolated home directories** — user homes are created with mode `0700` (`HOME_MODE` in `/etc/login.defs`), so users cannot read each other's files on the shared `/home` volume.

---

## Dynamic User Provisioning

No users are hardcoded in the image. Linux accounts for Keycloak-authenticated users are provisioned by the `user-sync` component, which creates each user's Linux account inside the running desktop pods ahead of their first RDP login.

The PAM session script `create-user.sh` (triggered via `xrdp-sesman`) exists as an additional, best-effort path, but PAM's `auth` phase always completes before the `session` phase where `pam_exec` calls this script — so it cannot reliably create an account in time for a user's *first* login. It should not be relied on as the primary provisioning mechanism (see `setup.md` for details).

---

## Scaling

### Manual scaling

```bash
kubectl scale deployment desktop-deployment --replicas=5 -n backend
```

### Automatic scaling (HPA)

The HPA automatically scales between 3 and 5 replicas based on CPU utilization. When average CPU across pods exceeds 70%, a new pod is added automatically.

```bash
kubectl get hpa -n backend
```

---

## Guacamole Integration

The desktop backend is exposed internally through the Kubernetes service `desktop-service`.

Guacamole connects to the desktop backend using the RDP protocol.

Connection parameters used by Guacamole:

- Protocol: RDP
- Hostname: `desktop-service.backend.svc.cluster.local`
- Port: `3389`

Connection flow:

Browser → Ingress → Guacamole → guacd → desktop-service → Desktop container

---

## Internal Connectivity Check

The NetworkPolicy `desktop-netpol` only allows RDP ingress from pods labelled
`app: guacd` or `app: desktop`, so an unlabelled test pod (e.g. a temporary
BusyBox pod) is blocked by design. Run the check from a desktop pod instead:

```bash
kubectl exec -n backend deploy/desktop-deployment -- \
  bash -c 'exec 3<>/dev/tcp/desktop-service/3389 && echo open'
```

Expected result:

open

---

After deployment, the desktop backend runs as a Kubernetes-managed container in the `backend` namespace.

It is reachable internally through `desktop-service` on port 3389 and can be used by Guacamole for browser-based desktop access.

---

## Recovery Behavior

Kubernetes automatically restores deleted desktop backend pods in order to maintain the desired replica count defined by the Deployment.

```bash
kubectl delete pod <pod-name> -n backend
kubectl get pods -n backend -l app=desktop
```

During testing:
- deleted pods were recreated automatically
- backend services remained accessible
- Guacamole desktop sessions remained functional after recovery operations

This confirms stable runtime behavior and recovery capability of the backend layer.