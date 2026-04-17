# Deployment (Week 1)

## Overview

This document describes how the authentication and database layer will be deployed and integrated into the Kubernetes system.

---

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

## Week 1 Goal

The objective of Week 1 is to define:

- how authentication and database services fit into the system
- how they will be deployed in Kubernetes
- how they interact with other layers

No full deployment is performed yet.