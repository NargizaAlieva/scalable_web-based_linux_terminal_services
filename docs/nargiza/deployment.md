# Deployment

## Overview

This document describes how the authentication and database layer will be deployed and integrated into the Kubernetes system.

---

# Concept and Design (Week 1)

## Components

The layer consists of:

- Keycloak (authentication service)
- PostgreSQL (database service)

---

## Namespace Usage

The services are deployed in separate namespaces:

- auth → Keycloak
- db → PostgreSQL

This separation improves organization, security, and maintainability.

---

## Deployment Concept

Each component will be deployed using:

- Kubernetes Deployment (for running containers)
- Kubernetes Service (for internal communication)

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

In Week 1, the authentication and database layer was conceptually designed as part of the overall system architecture.

The roles of Keycloak and PostgreSQL were defined, including their interaction with other components such as Guacamole and backend services. Additionally, the deployment approach using Kubernetes resources and the need for persistent storage were identified.

This phase established the foundation required for the implementation of the database layer in the following weeks.

---

# PostgreSQL Deployment and Implementation (Week 2)

## Components

The following component was deployed:

- PostgreSQL (database service)

---

## Namespace Usage

The database is deployed in the dedicated namespace:

- db → PostgreSQL

This ensures logical separation and better management of database resources.

---

## Deployment Configuration

PostgreSQL is deployed using a Kubernetes Deployment resource.

Key configuration details:

- Image: postgres:16
- Replicas: 1
- Container port: 5432
- Resource limits defined for CPU and memory

Environment variables are configured using a Kubernetes Secret to securely provide:

- database name
- username
- password

---

## Configuration Management

Two Kubernetes resources are used for configuration:

## Secret

A Secret is used to store sensitive data:

- POSTGRES_DB
- POSTGRES_USER
- POSTGRES_PASSWORD

This avoids hardcoding credentials in the deployment.

## ConfigMap

A ConfigMap is used for non-sensitive configuration:

- POSTGRES_PORT

---

## Service Configuration

An internal Kubernetes Service is created:

- Name: postgres-service
- Type: ClusterIP
- Port: 5432

The ClusterIP service enables internal communication between services inside the cluster using Kubernetes DNS.

---

## Integration in System Architecture

PostgreSQL is prepared as a central database service for later integration with Keycloak and, if required by the final system design, Guacamole.

It will be accessed by:

- Keycloak for authentication and user data
- Guacamole for configuration and session-related data

All services communicate using the internal DNS name:

`postgres-service`

---

## Persistence Consideration

For this stage, PostgreSQL is deployed without persistent storage.

Persistent Volume Claims (PVC) will be introduced in later stages to ensure data durability across container restarts.

---

## Summary (Week 2)

The PostgreSQL database has been successfully deployed in the Kubernetes cluster and is fully accessible within the db namespace.

The deployment includes secure configuration using Kubernetes Secrets, environment configuration using ConfigMaps, and internal communication via a ClusterIP service.

The database is now prepared for integration with authentication and backend components in the subsequent development phases.

---