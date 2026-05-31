# Structure Documentation

## Overview

This document describes the architectural role and internal structure of the Guacamole layer within the Kubernetes-based system.

The Guacamole layer acts as the browser-based access gateway between users and the remote desktop backend while integrating authentication and permission management services.

---

## Role in System Architecture

Within the overall system, the Guacamole layer is responsible for:

* receiving user access from the browser
* providing the web-based interface
* authenticating users through Keycloak
* retrieving permissions from PostgreSQL
* forwarding remote desktop communication through guacd
* connecting users to desktop sessions in the backend layer

This makes the layer a central integration point between external access and internal desktop services.

---

## Component Structure

The Guacamole layer consists of the following main components:

### Guacamole Web Application

This component provides the user interface in the browser.

It is the entry point for users who want to access remote desktop sessions.

The Guacamole application is responsible for:

* user session management
* integration with Keycloak through OIDC
* retrieval of permissions from PostgreSQL
* desktop connection management

---

### guacd

This component acts as the protocol proxy.

It processes remote access communication and connects the Guacamole application to the target desktop backend.

The guacd daemon handles:

* RDP communication
* protocol translation
* desktop session forwarding

---

### Keycloak

Keycloak provides centralized identity and access management.

It authenticates users before access is granted to the Guacamole application.

Authentication is performed through OpenID Connect (OIDC).

---

### PostgreSQL

PostgreSQL stores Guacamole-related information, including:

* users
* connection definitions
* connection parameters
* access permissions

This replaces the earlier static XML-based configuration approach.

---

## Communication Flow

The current communication flow is:

```text
Browser
→ Ingress
→ Guacamole
→ Keycloak Authentication
→ PostgreSQL Permissions
→ guacd
→ desktop-service
→ XFCE Desktop
```

The browser accesses the Guacamole web interface through Kubernetes Ingress.

Users are authenticated by Keycloak.

After successful authentication, Guacamole retrieves connection permissions from PostgreSQL and establishes the desktop connection through guacd.

---

## Separation of Responsibilities

The architecture separates responsibilities across multiple layers:

### Guacamole

Responsible for:

* browser access
* user sessions
* authentication integration
* connection management

### guacd

Responsible for:

* protocol communication
* RDP session forwarding

### Keycloak

Responsible for:

* user authentication
* identity management
* OIDC integration

### PostgreSQL

Responsible for:

* user permissions
* connection storage
* access control data

### Desktop Backend

Responsible for:

* Linux desktop sessions
* XFCE environment
* xrdp services

This separation improves maintainability, scalability, and fault isolation.

---

## Kubernetes-Oriented Structure

The Guacamole layer is deployed using Kubernetes resources.

The deployment consists of:

### Guacamole

* Deployment
* Service

### guacd

* Deployment
* Service

### Database Integration

* Secret for database credentials
* PostgreSQL service connection

### Authentication Integration

* OIDC Secret
* Keycloak service connection

### Ingress Integration

* Ingress resources
* ingress-nginx controller

This structure allows independent scaling and management of each component.

---

## Scalability Structure

The Guacamole deployment supports horizontal scaling through Kubernetes Deployments.

Multiple Guacamole replicas can run simultaneously:

```text
Guacamole Replica 1
Guacamole Replica 2
Guacamole Replica 3
```

Kubernetes Services distribute traffic between replicas through load balancing.

If a replica fails, Kubernetes automatically recreates the missing pod to maintain the configured replica count.

This architecture provides basic high-availability behavior and prepares the system for larger workloads.

---

## Repository Structure

Relevant project directories include:

```text
k8s/
├── backend/
│   ├── desktop/
│   └── guacamole/
│       ├── guacamole-deployment.yaml
│       ├── guacamole-service.yaml
│       ├── guacd-deployment.yaml
│       ├── guacd-service.yaml
│       └── guacamole-db-secret.yaml
│
├── auth/
│   └── keycloak/
│
├── ingress/
│
sql/
├── guacamole-initdb.sql
└── guacamole-demo-data.sql

infra/
└── kind-cluster.yaml
```

---

## Structure Outcome

The Guacamole layer evolved from a simple browser-to-desktop gateway into a fully integrated access platform.

The current architecture combines:

* browser-based access
* ingress routing
* centralized authentication
* database-based permission management
* remote desktop connectivity
* Kubernetes scalability

This structure supports authentication workflows, multi-user environments, and future high-availability extensions.