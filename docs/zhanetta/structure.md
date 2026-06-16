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
- creating Linux user accounts dynamically via PAM at login time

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

- `backend/desktop/entrypoint.sh` — starts dbus and xrdp at container startup
- `backend/desktop/create-user.sh` — PAM session script that creates Linux users dynamically
- `backend/desktop/xrdp-sesman` — PAM configuration for the xrdp session manager

### Kubernetes Deployment

The Deployment manages the lifecycle of desktop pods with:

- minimum 3 replicas always running
- pods distributed across different worker nodes
- readiness and liveness probes on port 3389
- CPU and memory resource limits per container
- credentials injected from Kubernetes Secret

### Kubernetes Service

The ClusterIP Service `desktop-service` provides stable internal access to the desktop backend on port 3389. It load balances RDP connections across all running desktop pods.

### Horizontal Pod Autoscaler (HPA)

The HPA automatically scales the number of desktop pods between 3 and 5 based on CPU utilization. When average CPU across pods exceeds 70%, a new pod is added automatically.

### Kubernetes Secret

The Secret `desktop-secret` stores the desktop user password and injects it into containers at runtime via environment variables. No credentials are hardcoded in the image.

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