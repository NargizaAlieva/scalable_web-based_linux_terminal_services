# Deployment

## Overview

This document describes how the authentication and database layer will be deployed and integrated into the Kubernetes system.

---

# Concept and Design (Week 1)

## Components

The authentication and database layer is composed of the following core components:

- **Keycloak** — responsible for authentication and access control
- **PostgreSQL** — responsible for persistent data storage

---

## Namespace Usage

The components are deployed in dedicated Kubernetes namespaces:

- `auth` → Keycloak
- `db` → PostgreSQL

This separation enhances security, simplifies management, and allows independent scaling of system components.

---

## Deployment Concept

Each component will be deployed using:

- **Deployments** are used to manage containerized applications
- **Services** provide stable internal endpoints for communication

Services communicate using Kubernetes DNS rather than fixed IP addresses.

---

## Integration in System Architecture

The authentication and database layer interacts with other components as follows:

User → Keycloak → Guacamole → Desktop Backend  
Keycloak ↔ PostgreSQL  
Guacamole ↔ PostgreSQL

Keycloak authenticates users and controls access.  
PostgreSQL stores user data, authentication-related information, and system configuration required by the platform.

---

## Persistence Strategy

PostgreSQL requires persistent storage to ensure data durability.

This will be implemented using Persistent Volume Claims (PVC), allowing data to survive container restarts.

---

## Summary (Week 1)

In Week 1, the authentication and database layer was designed as part of the overall system architecture. The responsibilities of Keycloak and PostgreSQL, their interaction with other components, and the Kubernetes-based deployment strategy were defined. Additionally, the need for persistent storage was identified.

This design phase provides the foundation for the implementation carried out in subsequent weeks.

---

# PostgreSQL Deployment and Implementation (Week 2)

## Deployment Configuration

PostgreSQL was deployed using a Kubernetes Deployment with the following configuration:

- **Image:** `postgres:16`
- **Replicas:** `1`
- **Container Port:** `5432`
- **Resource Limits:** configured for CPU and memory

Sensitive configuration values are injected via environment variables sourced from Kubernetes Secrets.

---

## Configuration Management

## Secret

A Secret is used to store sensitive data:

- `POSTGRES_DB`
- `POSTGRES_USER`
- `POSTGRES_PASSWORD`

This avoids hardcoding credentials in the deployment.

## ConfigMap

A ConfigMap is used for non-sensitive configuration:

- `POSTGRES_PORT`

---

## Service Configuration

An internal Kubernetes Service is created:

- **Name:** `postgres-service`
- **Type:** `ClusterIP`
- **Port:** `5432`

The service is accessible within the cluster via its DNS name:

- `postgres-service`

---

## Connectivity Verification


To validate the deployment, internal connectivity was tested using a temporary client container within the cluster.

The PostgreSQL instance was successfully accessed via the service name, confirming correct service configuration and proper DNS-based service discovery.

---

## Summary (Week 2)

In Week 2, PostgreSQL was successfully deployed and integrated into the Kubernetes cluster. The implementation includes secure credential management using Secrets, flexible configuration via ConfigMaps, and verified internal connectivity through a ClusterIP service.

This establishes a stable and functional database layer, ready for integration with authentication and backend components in the following phases.

---

# Keycloak Deployment and Implementation (Week 4)

## Deployment Configuration

Keycloak was deployed using a Kubernetes Deployment with the following configuration:

- **Image:** `quay.io/keycloak/keycloak:26.0`
- **Replicas:** `1`
- **Container Port:** `8080`
- **Mode:** development mode (`start-dev`)

Sensitive configuration values such as admin credentials and database access are provided via Kubernetes Secrets.

---

## Database Integration

Keycloak is configured to use PostgreSQL as its external database.

The connection is established using:

- **Host:** `postgres-service.db.svc.cluster.local`
- **Database:** `postgres_db`
- **Credentials:** provided via Secret

This enables persistent storage of authentication data, including users, roles, and sessions.

---

## Service Configuration

A Kubernetes Service is created to expose Keycloak internally:

- **Name:** `keycloak-service`
- **Type:** `ClusterIP`
- **Port:** `8080`

The service provides a stable internal endpoint:
`keycloak-service.auth.svc.cluster.local`

This allows other components in the cluster to communicate with Keycloak using DNS-based service discovery.

---

## Summary (Week 4)

In Week 4, Keycloak was successfully deployed and integrated with PostgreSQL.

The authentication service is operational and accessible within the cluster, providing a centralized identity provider for the system.