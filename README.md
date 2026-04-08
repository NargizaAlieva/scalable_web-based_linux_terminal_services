# Scalable Web-Based Terminal Services (Group 7)

## Project Overview
This project implements a scalable web-based terminal infrastructure using Kubernetes.  
Users can access Linux-based desktops through a web browser without requiring local installation.

The system is designed to support horizontal scaling, high availability, and modular deployment.

---

## Architecture Overview

The system consists of the following layers:

- Ingress Layer
  - nginx (Kubernetes Ingress Controller)
- Guacamole Layer
  - Apache Guacamole (web access to remote desktops)
- Authentication Layer
  - Keycloak or Authentik
- Database Layer
  - Stores user configuration and session data
- Backend Layer
  - Debian-based containers with xfce and xrdp (virtual desktops)

The Guacamole and Backend layers are designed to be horizontally scalable.

---

## Technology Stack

- Kubernetes (kind / minikube)
- Docker Engine
- nginx Ingress Controller
- Apache Guacamole
- Debian 13 (base image)
- xfce + xrdp
- Keycloak / Authentik
- GitLab (source control & CI)

---

## Target Environment

Important:

The project must run on the official test environment:

- Debian 13 (amd64)
- Docker (latest)
- Kubernetes (kind or minikube)

---

## Repository Structure

k8s/
  kind-cluster.yaml
  ingress/
  backend/
  auth/
  db/

docs/
  week1-setup.md
  deployment-guide.md

---

## Cluster Setup (Person 1 Responsibility)

### Prerequisites

Install the following tools:

- kubectl
- kind

---

### Install Docker (amd64) (Only if you don't have Docker engine in your VM)

```bash
sudo apt update
sudo apt install -y ca-certificates curl gnupg
```

```bash
sudo install -m 0755 -d /etc/apt/keyrings
```

```bash
curl -fsSL https://download.docker.com/linux/debian/gpg | \
sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
```

```bash
sudo chmod a+r /etc/apt/keyrings/docker.gpg
```

```bash
echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian trixie stable" | \
sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
```

```bash
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
```

```bash
sudo systemctl start docker
sudo systemctl enable docker
```

Test:

```bash
docker run hello-world
```

---

### Install kubectl

```bash
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
chmod +x kubectl
sudo mv kubectl /usr/local/bin/
``` 

---

### Install kind

```bash
curl -Lo ./kind https://kind.sigs.k8s.io/dl/latest/kind-linux-amd64
chmod +x ./kind
sudo mv ./kind /usr/local/bin/kind
```

---

### Create Kubernetes Cluster

```bash
kind create cluster --config k8s/kind-cluster.yaml
```

---

### Verify Cluster

```bash
kubectl get nodes
kubectl get pods -A
```

---

### Create Namespaces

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

## Deployment Standards

### Naming Conventions

- Deployment: <app>-deployment
- Service: <app>-service
- ConfigMap: <app>-config
- Secret: <app>-secret

---

### Labels

app: <app-name>
tier: <frontend|backend|db>
project: group7

---

## Scaling Strategy

- Stateless services → Deployment with multiple replicas
- Stateful services → special handling (StatefulSet / DB HA)
- Backend + Guacamole must support horizontal scaling

---

## Testing (Week 1)

### Node Check

```bash
kubectl get nodes
```

### Pod Scheduling Test

```bash
kubectl run test-nginx --image=nginx --restart=Never -n backend
kubectl get pods -n backend
kubectl delete pod test-nginx -n backend
```

---

## Documentation

Each team member must contribute to:

- setup documentation
- deployment instructions
- testing results

---

## Notes

- All services must communicate via Kubernetes DNS
- No hardcoded IP addresses
- Secrets must not be stored in plain YAML

---

## Authors

Group 7 – Cloud Computing Project
