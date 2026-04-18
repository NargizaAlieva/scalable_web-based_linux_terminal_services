# Structure

## Overview

This document describes how the authentication and database layer is organized within the project structure and how it integrates into the overall system architecture.

---

# Structure Design (Week 1)

## Relevant Directories

The authentication and database layer is organized in the following directories:

- `k8s/auth/keycloak/`
- `k8s/db/postgres/`

These directories define the structure for deploying and managing the authentication and database components within the Kubernetes environment.

---

## Namespace Mapping

Each component is assigned to a dedicated namespace:

- `auth` → Keycloak
- `db` → PostgreSQL

This separation improves organization, enhances security through isolation, and simplifies resource management.

---

## Role in System Architecture

The authentication and database layer interacts with other system components as follows:

- the authentication service provides user identity verification
- other components rely on stored data
- all services communicate using Kubernetes DNS

This ensures loose coupling between components while maintaining efficient communication.

---

## Purpose of This Layer

This layer provides:

- secure user authentication
- centralized data storage
- a persistent and reliable system state

These functions ensure consistency of user identity and system data across the platform.

---

## Summary (Week 1)

In Week 1, the structure of the authentication and database layer was defined at a conceptual level.

The relevant directories, namespace separation, and responsibilities of Keycloak and PostgreSQL were established. The role of this layer within the distributed system architecture was clarified.

This forms the foundation for implementing and deploying the database and authentication components.

---

# PostgreSQL Structure (Week 2)

## Directory Implementation

The PostgreSQL deployment was implemented in:

- `k8s/db/postgres/`

This directory contains the Kubernetes manifests used to deploy and configure the database service.

---

## Implemented Resources

The following resources were created and applied:

- `deployment.yaml` – defines and manages the PostgreSQL container
- `service.yaml` – enables internal communication within the cluster
- `secret.yaml` – provides secure database credentials
- `configmap.yaml` – provides non-sensitive configuration

---

## Resource Interaction

After deployment, the resources operate together as follows:

- the **Deployment** creates and maintains the PostgreSQL pod
- the **Secret** supplies secure credentials to the container
- the **ConfigMap** provides configuration values
- the **Service** exposes PostgreSQL internally via a stable DNS name

This ensures that the database is properly configured, securely managed, and accessible to other services.

---

## Verification

The implementation was validated by deploying all manifests and verifying that:

- the PostgreSQL pod reached the **Running** state
- the Service enabled internal communication via `postgres-service`
- the database was accessible using the configured credentials

---

## Summary (Week 2)

In Week 2, the PostgreSQL structure was implemented and validated within the Kubernetes environment.

All required Kubernetes resources were deployed and verified, ensuring that the database is correctly configured and accessible inside the cluster.

This confirms that the database layer is operational and ready for integration with authentication and other system components in the next stages.