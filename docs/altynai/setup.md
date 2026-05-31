# Setup Documentation

## Overview

This document describes the setup process of the Guacamole layer within the Kubernetes-based system.

The purpose of this layer is to provide browser-based access to remote desktop sessions while integrating authentication, authorization, and connection management services.

The Guacamole layer acts as the access gateway between end users and the desktop backend.

---

## Core Technologies

### Apache Guacamole

Apache Guacamole is a clientless remote desktop gateway.

It allows users to connect to remote systems directly through a web browser without installing local client software.

In this project, Guacamole provides browser-based access to Linux desktop environments running inside Kubernetes.

### guacd

guacd is the proxy daemon used by Apache Guacamole.

It handles communication between the Guacamole web application and remote desktop protocols.

In this project, guacd forwards RDP traffic between Guacamole and the desktop backend.

### Keycloak

Keycloak provides centralized identity and access management.

It is used to authenticate users through OpenID Connect (OIDC) before granting access to Guacamole.

### PostgreSQL

PostgreSQL is used as the persistent storage backend for Guacamole.

It stores:

* users
* connection definitions
* connection parameters
* access permissions

---

## Supported Protocols

Apache Guacamole supports multiple remote access protocols, including:

* RDP
* VNC
* SSH

For this project, the primary protocol is RDP because the desktop backend provides Linux desktop access through xrdp.

---

## System Architecture

The final connection flow is:

```text
Browser
→ Ingress
→ Guacamole
→ Keycloak (OIDC)
→ PostgreSQL Permissions
→ guacd
→ Desktop Backend
→ XFCE Desktop
```

This architecture provides browser-based desktop access while supporting centralized authentication and permission management.

---

## Local Cluster Setup

The project uses a local Kubernetes cluster created with Kind.

Create the cluster using:

```bash
kind create cluster --name group7-cluster --config ./infra/kind-cluster.yaml
```

Namespaces used by the project:

```bash
kubectl create namespace ingress
kubectl create namespace backend
kubectl create namespace auth
kubectl create namespace db
```

---

## Ingress Setup

Install the ingress-nginx controller:

```bash
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml
```

Apply the ingress patch:

```bash
kubectl patch deployment/ingress-nginx-controller \
-n ingress-nginx \
--type merge \
--patch-file ./k8s/ingress/ingress-patch.yaml
```

The ingress controller provides access through:

```text
http://hello.local/guacamole/
http://keycloak.local/
```

---

## Host Configuration

The local hosts file must contain:

```text
127.0.0.1 hello.local
127.0.0.1 keycloak.local
```

Windows hosts file location:

```text
C:\Windows\System32\drivers\etc\hosts
```

---

## Guacamole OIDC Secret

Before deploying Guacamole, create the OIDC secret:

```bash
kubectl create secret generic guacamole-oidc-secret \
--from-literal=OPENID_CLIENT_SECRET=<client-secret> \
-n backend
```

The client secret is obtained from the Keycloak Guacamole client configuration.

---

## Deployment Setup

Apply all Kubernetes manifests:

```bash
kubectl apply -R -f ./k8s
```

Restart deployments if necessary:

```bash
kubectl rollout restart deployment guacamole-deployment -n backend
kubectl rollout restart deployment keycloak-deployment -n auth
kubectl rollout restart deployment desktop-deployment -n backend
```

---

## Guacamole Database Initialization

Create the Guacamole database:

```bash
kubectl exec -it -n db <postgres-pod> \
-- psql -U postgres_user -d postgres \
-c "CREATE DATABASE guacamole_db;"
```

Import the Guacamole schema:

```bash
kubectl cp ./sql/guacamole-initdb.sql \
db/<postgres-pod>:/tmp/guacamole-initdb.sql

kubectl exec -it -n db <postgres-pod> \
-- psql -U postgres_user \
-d guacamole_db \
-f /tmp/guacamole-initdb.sql
```

Import demo data:

```bash
kubectl cp ./sql/guacamole-demo-data.sql \
db/<postgres-pod>:/tmp/guacamole-demo-data.sql

kubectl exec -it -n db <postgres-pod> \
-- psql -U postgres_user \
-d guacamole_db \
-f /tmp/guacamole-demo-data.sql
```

---

## Validation Access

Guacamole:

```text
http://hello.local/guacamole/
```

Demo user:

```text
Username: testuser
Password: test123
```

Keycloak Admin Console:

```text
http://keycloak.local/
```

Administrator credentials:

```text
Username: admin
Password: admin123
```

---

## Setup Outcome

The setup process provides:

* browser-based desktop access
* Kubernetes-based deployment
* ingress routing
* Keycloak authentication
* PostgreSQL-based permission management
* Guacamole desktop connection management
* scalable multi-instance deployment support

This environment forms the foundation for authentication, desktop access, scaling, and high-availability testing in later project stages.