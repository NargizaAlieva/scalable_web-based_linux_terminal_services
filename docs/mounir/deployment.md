# Deployment Instruction (Week 1)

## Overview

This document describes how to deploy resources into the Kubernetes cluster.

---

## Cluster Startup

Ensure the cluster is running:

---

## Apply Namespace Configuration
```bash
kubectl create namespace ingress
kubectl create namespace backend
kubectl create namespace auth
kubectl create namespace db
```

---

## Deployment Workflow
1. Create ConfigMap (if needed)
2. Create Secret (if needed)
3. Apply Deployment
4. Apply Service

---

## Example Deployment Command
```bash
kubectl apply -f deployment.yaml
kubectl apply -f service.yaml
```

---

## Verify Deployment
```bash
kubectl get pods -n <namespace>
kubectl get services -n <namespace>
```

---

## Naming Conventions
- Deployment: <app>-deployment
- Service: <app>-service

---

## Labels
```yaml
app: <app-name>
tier: <frontend|backend|db>
project: group7
```

---

## Notes
- All services must use Kubernetes DNS
- No direct IP usage
- Use ConfigMaps and Secrets for configuration

---
