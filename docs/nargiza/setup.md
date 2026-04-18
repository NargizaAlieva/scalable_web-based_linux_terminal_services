# Setup

## Overview

This document presents the core concepts of the identity and database layer within the system.

The focus is on how user authentication and data persistence are handled in a Kubernetes-based environment, and how these components interact to provide a reliable and consistent system state.

The system follows a distributed architecture where components operate independently and communicate through defined interfaces.

---

## Identity and Authentication

Authentication is the process of verifying the identity of a user.

In this system, authentication is handled by Keycloak, which acts as a centralized identity provider. It manages user authentication and issues tokens that are used by other services to authorize access without requiring them to handle credentials directly.

Keycloak is planned to use PostgreSQL to store authentication-related data such as user credentials, roles, sessions, and configuration.

---

## Database

A database is required to store structured data that must persist beyond the lifecycle of individual containers.

PostgreSQL is selected because it is reliable, widely used in production environments, and well-suited for managing structured relational data in distributed systems.

---

## Role of the Database in the System

PostgreSQL is intended to serve as the central persistent data layer of the platform.

It stores user data, authentication-related information, system configuration, and other persistent records required by the system. As a shared component, it ensures that all services operate on consistent and reliable data.

In a distributed system, this centralized data layer enables coordination between services, maintains consistency, and supports recovery after failures.

---

## PostgreSQL and ACID Properties

PostgreSQL provides ACID-compliant transactions, ensuring Atomicity, Consistency, Isolation, and Durability, which guarantee reliable and consistent data handling in distributed environments.

---

## Persistence

Containers are ephemeral by default, meaning data is lost when they restart or are recreated.

To ensure durability, persistent storage is required.

In Kubernetes, this is achieved using:

* Persistent Volumes (PV)
* Persistent Volume Claims (PVC)

These allow data to exist independently of container lifecycles and survive restarts or failures.

---

## Interaction Between Identity and Database

Keycloak and PostgreSQL are designed to work together to provide authentication and persistent storage.

Keycloak handles authentication and relies on PostgreSQL to store and retrieve user data. PostgreSQL ensures that this data remains consistent and available across the system.

This separation improves modularity, scalability, and maintainability.

---

## Authentication Flow (High-Level)

A user sends a login request, which will be processed by Keycloak. After successful validation, Keycloak issues a token that is used by other services (e.g., Guacamole) to verify the user’s identity and grant access.

---

## Summary (Week 1)

In Week 1, the identity and database layer was designed at a conceptual level.

The roles of Keycloak and PostgreSQL were defined, along with their interaction and the importance of persistence in container-based systems.

This establishes the foundation for implementation in the following stages.

---

## PostgreSQL Setup (Week 2)

### Overview

PostgreSQL is deployed as the primary relational database within the Kubernetes environment and serves as the central component for persistent data storage.

---

### Deployment

PostgreSQL is deployed as a containerized application using Kubernetes resources:

* **Secrets** for sensitive data such as credentials
* **ConfigMaps** for non-sensitive configuration

An internal ClusterIP Service exposes PostgreSQL within the cluster, allowing secure communication between services.

Internal connectivity was verified by successfully connecting to the database from within the cluster.

---

### Role in the System

PostgreSQL provides reliable data storage, structured data management, and supports concurrent access by multiple services.

It forms the backbone of the persistence layer, ensuring that critical data is stored securely and consistently.

---

### Future Persistence Configuration

Persistent storage will be implemented using Persistent Volume Claims (PVC), ensuring that:

* data survives container restarts
* the system remains stable under failures
* durability requirements are met

---

### Summary (Week 2)

In Week 2, PostgreSQL was successfully deployed and made accessible via an internal service.

Secure configuration using Secrets and ConfigMaps was implemented, and internal connectivity was verified.

This prepares the system for further steps, including persistence configuration and integration with the authentication layer.