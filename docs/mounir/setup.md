# Setup Documentation (Week 1)

## Overview

This documentation describes how to set up the Kubernetes cluster for Group 7.

The setup is designed to work on the required environment:

- Debian 13 (amd64)
- Docker Engine
- kind (Kubernetes in Docker)

---

## Prerequisites

Ensure the following tools are installed:

- Docker Engine
- kubectl
- kind

---

## Install Docker
```bash
sudo apt update
sudo apt install -y ca-certificates curl gnupg

sudo install -m 0755 -d /etc/apt/keyrings

curl -fsSL https://download.docker.com/linux/debian/gpg | \
sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg

sudo chmod a+r /etc/apt/keyrings/docker.gpg

echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian trixie stable" | \
sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

sudo systemctl start docker
sudo systemctl enable docker
```
Test:
```bash
docker run hello-world
```

---

## Install kubectl
```bash
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
chmod +x kubectl
sudo mv kubectl /usr/local/bin/
```

---

## Install kind
```bash
curl -Lo ./kind https://kind.sigs.k8s.io/dl/latest/kind-linux-amd64
chmod +x ./kind
sudo mv ./kind /usr/local/bin/kind
```

---

## Create Kubernetes Cluster
```bash
kind create cluster --config k8s/kind-cluster.yaml
```

---

## Verify Installation
```bash
kubectl get nodes
kubectl get pods -A
```
Expected:
- 3 nodes (1 control-plane, 2 workers)
- system pods running

---

## Namespace Setup
```bash
kubectl create namespace ingress
kubectl create namespace backend
kubectl create namespace auth
kubectl create namespace db
```

Verify:
```bash
kubectl get namespaces
```

---

# Week 2 - Cluster Configuration & Templates

## Repository Structure

The Kubernetes resources are organized as follows:
```
k8s/
    base/
        templates/
        examples/
    ingress/
    backend/
    auth/
    db/
```

---

## Naming Conventions

All resources must follow these naming rules:

- Deployment: <app>-deployment
- Service: <app>-service
- ConfigMap: <app>-config
- Secret: <app>-secret

---

## Labels

All Kubernetes resources must include the following labels:

```yaml
app: <app-name>
tier: <frontend|backend|db|auth|ingress>
project: group7
```

---

## Base Templates

Reusable templates are provided in:

- k8s/base/templates/deployment.yaml
- k8s/base/templates/service.yaml

**These templates must be used by all team members for consistency !!!**

---

## Configuration Management

- ConfigMaps are used for non-sensitive configuration
- Secrets are used for credentials(e.g. passwords)

Examples are available in:

- k8s/base/examples/...

---

# Week 3

