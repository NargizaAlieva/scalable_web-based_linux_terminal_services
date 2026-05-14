# Deployment Instruction

## Overview

This document describes how to deploy the desktop backend into the Kubernetes cluster.


The desktop backend provides containerized Linux desktop environments that will later be accessed through the Guacamole service.

---

## Components

The desktop backend consists of:

- Desktop container (Debian 13 + XFCE + xrdp)
- Kubernetes Deployment
- Kubernetes Service

The container provides the runtime environment, while Kubernetes manages its execution and networking.

---

## Namespace Usage

The desktop backend is deployed in the dedicated namespace:

- backend → desktop container

This ensures logical separation from other system components such as ingress, authentication, and database services.

---

## Deployment Concept

The desktop backend is deployed using:

- **Deployment** — manages container lifecycle and replicas
- **Service** — provides internal network access inside the cluster

The Deployment ensures that the desktop container is running, while the Service allows other components (such as Guacamole) to connect to it.

---

## Files

The following Kubernetes manifests are used:

- `k8s/backend/desktop/deployment.yaml`
- `k8s/backend/desktop/service.yaml`

---

## Deployment Steps

Apply the resources:

```bash
kubectl apply -f k8s/backend/desktop/deployment.yaml
kubectl apply -f k8s/backend/desktop/service.yaml
```
---

## Verification

Check if the desktop backend is running:

```bash
kubectl get pods -n backend
kubectl get services -n backend
```

---

## Image Build

Before deploying the desktop backend, the Docker image must be built locally.

Command:
```bash
docker build -t desktop:latest backend/desktop/
```

For a kind cluster, the image must be loaded into the cluster:

Command:
```bash
kind load docker-image desktop:latest --name group7-cluster
```

---

## Guacamole Integration

The desktop backend is exposed internally through the Kubernetes service `desktop-service`.

Guacamole connects to the desktop backend using the RDP protocol.

Connection parameters:

- Protocol: RDP
- Hostname: desktop-service
- Port: 3389
- Username: desktopuser

If Guacamole runs outside the `backend` namespace, the full internal DNS name can be used:

desktop-service.backend.svc.cluster.local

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

nc -zv desktop-service 3389

Expected result:

desktop-service (...) 3389 open

---

After deployment, the desktop backend runs as a Kubernetes-managed container in the `backend` namespace.

It is reachable internally through `desktop-service` on port 3389 and can be used by Guacamole for browser-based desktop access.

---

## Scaling Capability

The desktop backend supports horizontal scaling through Kubernetes Deployments.

Scaling can be performed dynamically using:

```bash
kubectl scale deployment desktop-deployment --replicas=<count> -n backend
```

During validation, the backend was successfully scaled from:
- 1 → 3 replicas
- 3 → 5 replicas

The Kubernetes service automatically updated backend endpoints and continued routing traffic correctly during scaling operations.

---

## Recovery Behavior

Kubernetes automatically restores deleted desktop backend pods in order to maintain the desired replica count defined by the Deployment.

During testing:
- deleted pods were recreated automatically
- backend services remained accessible
- Guacamole desktop sessions remained functional after recovery operations

This confirms stable runtime behavior and recovery capability of the backend layer.

---

## Resource Configuration

The desktop backend deployment defines CPU and memory requests and limits for each desktop container.

Current resource configuration:

```yaml
requests:
  cpu: "100m"
  memory: "128Mi"
limits:
  cpu: "500m"
  memory: "512Mi"
```

The configuration was verified using:

```bash
kubectl describe deployment desktop-deployment -n backend
```

Result:

- resource requests and limits are applied to the desktop backend container
- Kubernetes can schedule desktop pods based on defined minimum resource requirements
- memory and CPU usage are limited per container
- the desktop backend remains horizontally scalable with the configured resource limits