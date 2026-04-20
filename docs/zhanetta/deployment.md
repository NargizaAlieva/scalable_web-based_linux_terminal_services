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