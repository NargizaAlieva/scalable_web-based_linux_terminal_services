# Scalable Web-Based Terminal Services (Group 7)

## Project Overview
This project implements a scalable web-based terminal infrastructure using Kubernetes.  
Users can access Linux-based desktops through a web browser.

The system is designed for:
- horizontal scalability
- high availability
- modular architecture

---

## Architecture

The system consists of the following layers:

- Ingress (nginx)
- Guacamole (web access layer)
- Authentication (Keycloak / Authentik)
- Database (user/session storage)
- Backend (Debian + xfce + xrdp)

---

## Technology Stack

- Kubernetes (kind / minikube)
- Docker Engine
- nginx Ingress
- Apache Guacamole
- Debian 13
- xfce + xrdp

---

## Target Environment

Important:

The project must run on:

- Debian 13 (amd64)
- Docker (latest)
- Kubernetes (kind or minikube)

---

## Documentation

Detailed documentation is available in the `docs/` folder:

- Setup Guide: docs/setup.md
- Deployment Instructions: docs/deployment.md
- Testing Results: docs/testing.md

---

## Quick Start

```bash
# create cluster
kind create cluster --config k8s/kind-cluster.yaml

# verify
kubectl get nodes

# create namespaces
kubectl create namespace ingress
kubectl create namespace backend
kubectl create namespace auth
kubectl create namespace db

# deploy PostgreSQL
kubectl apply -f k8s/db/postgres/
kubectl get pods -n db

# execute database schema (Linux/macOS)
# replace <postgres-pod> with the actual pod name from kubectl get pods -n db
kubectl exec -i <postgres-pod> -n db -- psql -U postgres_user -d postgres_db < k8s/db/postgres/init.sql

# execute database schema (PowerShell)
Get-Content .\k8s\db\postgres\init.sql | kubectl exec -i <postgres-pod> -n db -- psql -U postgres_user -d postgres_db

# deploy Keycloak
kubectl apply -f k8s/auth/keycloak/
kubectl get pods -n auth
kubectl get svc -n auth

# access Keycloak locally
kubectl port-forward -n auth svc/keycloak-service 8080:8080
```

---

## Repository Structure

```
k8s/
  kind-cluster.yaml
  ingress/
  backend/
  auth/
  db/

docs/(your name)
  setup.md
  deployment.md
  testing.md
```

## Kubernetes Structure

The k8s/ directory is organized by system layers:

- ingress/ -> handles external traffic (nginx ingress)
- backend/ -> contains desktop and Guacamole services
- auth/ -> authentication services (Keycloak / Authentik)
- db/ -> database services (PostgreSQL)

Each folder maps directly to a Kubernetes namespace.

For a detailed explanation, see:
👉 [Detailed Kubernetes Structure](docs/mounir/structure.md)

---

## Responsibilities

Mounir (Cluster Foundation):
- Kubernetes cluster setup
- namespace management
- deployment standards
- scaling foundation

---

## Notes

- All services communicate via Kubernetes DNS
- No hardcoded IP addresses
- Secrets must not be stored in plain YAML

---

## Authors

Group 7 – Cloud Computing Project
