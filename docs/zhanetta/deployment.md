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
- `backend/desktop/entrypoint.sh` — container startup script (starts dbus and xrdp)
- `backend/desktop/create-user.sh` — PAM script for dynamic Linux user creation
- `backend/desktop/xrdp-sesman` — PAM configuration for xrdp session manager

### Kubernetes manifests

- `k8s/backend/desktop/nfs-server.yaml` — NFS provisioner Deployment/Service/RBAC and the `nfs` StorageClass
- `k8s/backend/desktop/user-home-pvc.yaml` — `desktop-home-pvc` (ReadWriteMany, backed by the `nfs` StorageClass)
- `k8s/backend/desktop/deployment.yaml` — Deployment with 3 replicas, health probes, resource limits
- `k8s/backend/desktop/service.yaml` — ClusterIP Service on port 3389
- `k8s/backend/desktop/desktop-hpa.yaml` — HPA (min 3, max 5 replicas)
- `k8s/backend/desktop/desktop-secret.yaml` — Secret for desktop user password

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

### Step 5 — Apply the Deployment and Service

```bash
kubectl apply -f k8s/backend/desktop/deployment.yaml
kubectl apply -f k8s/backend/desktop/service.yaml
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

---

## Dynamic User Provisioning

Users are created automatically at login time via PAM. When a user connects through Guacamole, xrdp calls the PAM session script `create-user.sh`, which creates a Linux account if it does not already exist.

This means no users are hardcoded in the image. Any user authenticated through Keycloak will automatically receive a Linux account on first login.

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

The RDP port can be tested from inside the cluster using a temporary BusyBox pod.

Command:
```bash
kubectl run rdp-test --image=busybox -n backend -it --rm -- sh
```

Inside the container:

```bash
nc -zv desktop-service 3389
```

Expected result:

desktop-service (...) 3389 open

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