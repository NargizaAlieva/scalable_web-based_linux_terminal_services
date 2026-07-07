# Structure Documentation

## Overview

This document describes the architectural role and internal structure of the desktop backend layer.

The desktop backend provides the Linux-based runtime environment in which remote desktop sessions are executed. Users access full XFCE desktop environments through a web browser via Apache Guacamole and xrdp.

---

## Role in System Architecture

The desktop backend layer is responsible for:

- providing containerized Linux desktop environments based on Debian 13
- exposing remote desktop access through xrdp on port 3389
- serving as the runtime target for Guacamole RDP connections
- supporting multiple concurrent users through horizontal scaling
- hosting the dynamically provisioned Linux user accounts (created by the
  `user-sync` component ahead of first login, with a PAM script as fallback)

---

## Component Structure

### Docker Image

The custom Docker image is built from `backend/desktop/Dockerfile` and includes:

- Debian 13 as the base operating system
- XFCE as the desktop environment
- xrdp as the remote desktop server
- dbus for inter-process communication required by XFCE
- openssl for secure password hashing
- PAM modules for authentication and dynamic user creation

Supporting files:

- `backend/desktop/entrypoint.sh` — starts xrdp-sesman and xrdp at container startup (D-Bus is started automatically by `startxfce4` when the XFCE session launches, not by this script)
- `backend/desktop/create-user.sh` — PAM session script intended for dynamic Linux user creation; in practice it cannot create an account in time for a user's first login (see `setup.md`), so the `user-sync` component is the actual provisioning mechanism
- `backend/desktop/xrdp-sesman` — PAM configuration for the xrdp session manager

### Kubernetes Deployment

The Deployment manages the lifecycle of desktop pods with:

- minimum 3 replicas always running
- pods distributed across different worker nodes
- readiness and liveness probes that check the `xrdp-sesman` process (`pgrep -x xrdp-sesman`), not just whether port 3389 is open
- CPU and memory resource limits per container
- credentials injected from Kubernetes Secret
- `/home` mounted from a ReadWriteMany PVC (`desktop-home-pvc`) backed by an in-cluster NFS server, so user data survives pod restarts and is shared across nodes
- a PodDisruptionBudget (`desktop-pdb`) to keep sessions available during voluntary disruptions
- the `RuntimeDefault` seccomp profile and dropped `NET_RAW` capability (the container itself must run as root for PAM/setuid session handling — see `deployment.md`, Security Configuration)
- a NetworkPolicy (`desktop-netpol`) restricting RDP ingress to guacd and desktop pods

### Kubernetes Service

The ClusterIP Service `desktop-service` provides stable internal access to the desktop backend on port 3389. It load balances RDP connections across all running desktop pods.

### Horizontal Pod Autoscaler (HPA)

The HPA automatically scales the number of desktop pods between 3 and 5 based on CPU utilization. When average CPU across pods exceeds 70%, a new pod is added automatically.

### Kubernetes Secret

The Secret `desktop-secret` stores the fallback `desktopuser` password and injects it into containers at runtime via environment variables. No credentials are hardcoded in the image. The committed manifest ships with a placeholder value (`CHANGE_ME_BEFORE_DEPLOY`) that must be overwritten with a real password before deploying — see `deployment.md`.

---

## File Structure

`backend/desktop/Dockerfile`          — image definition

`backend/desktop/entrypoint.sh`       — container startup script

`backend/desktop/create-user.sh`      — PAM dynamic user creation script

`backend/desktop/xrdp-sesman`         — PAM configuration for xrdp

`k8s/backend/desktop/deployment.yaml`   — Deployment (3 replicas, probes, resource limits)

`k8s/backend/desktop/service.yaml`      — ClusterIP Service on port 3389

`k8s/backend/desktop/desktop-hpa.yaml`  — HPA (min 3, max 5 replicas)

`k8s/backend/desktop/desktop-secret.yaml` — Secret for desktop credentials

`k8s/backend/desktop/desktop-pdb.yaml`  — PodDisruptionBudget (minAvailable: 2)

`k8s/backend/desktop/nfs-server.yaml`   — in-cluster NFS server backing the `nfs` StorageClass

`k8s/backend/desktop/user-home-pvc.yaml` — `desktop-home-pvc`, the ReadWriteMany PVC mounted at `/home`

`k8s/backend/desktop/desktop-networkpolicy.yaml` — NetworkPolicy restricting RDP ingress to guacd and desktop pods

All resources are deployed into the `backend` namespace.

---

## Communication Flow
Browser → Nginx Ingress → Guacamole → guacd → desktop-service (ClusterIP, port 3389) → Desktop pod (xrdp → XFCE session)

The desktop backend does not interact with the browser directly. All access is mediated through Guacamole and guacd.

---

## Separation of Responsibilities

| Layer | Responsibility |
|-------|---------------|
| Desktop backend (this layer) | Linux desktop runtime, xrdp, user sessions |
| Guacamole | Browser-based access, RDP gateway |
| Ingress | External traffic routing |
| Keycloak | User authentication |
| PostgreSQL | Session and user data persistence |

---

## Scalability

The desktop backend fulfills the linear scalability requirement for Layer 4:

- baseline: 3 pods always running
- manual scaling: `kubectl scale deployment desktop-deployment --replicas=5 -n backend`
- automatic scaling: HPA adds pods when CPU exceeds 70%
- maximum: 5 pods

Each pod runs independently on a separate worker node, allowing multiple users to work concurrently without interference.