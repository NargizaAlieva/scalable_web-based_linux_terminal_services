# Deployment Instruction

## Overview

This document describes how to deploy the desktop backend into the Kubernetes cluster.

The desktop backend is deployed in the `backend` namespace.

---

## Files

The desktop backend uses the following Kubernetes manifests:

- `k8s/backend/desktop/deployment.yaml`
- `k8s/backend/desktop/service.yaml`

---

## Deployment Steps

Apply the resources:

```bash
kubectl apply -f k8s/backend/desktop/deployment.yaml
kubectl apply -f k8s/backend/desktop/service.yaml