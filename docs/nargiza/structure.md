# Structure (Week 1)

## Overview

This document describes how the authentication and database layer is organized within the project structure.

---

## Relevant Directories

Responsible for the following folders:

- k8s/auth/keycloak/
- k8s/db/postgres/

These directories contain the Kubernetes manifests for authentication and database services.

---

## Namespace Mapping

Each component is mapped to a dedicated namespace:

- auth → Keycloak
- db → PostgreSQL

This ensures logical separation and easier management of resources.

---

## Role in System Architecture

The authentication and database layer integrates with other parts of the system:

- Guacamole uses authentication for user access
- backend services depend on stored data
- all services communicate through Kubernetes DNS

---

## Purpose of This Layer

This layer provides:

- secure user authentication
- centralized data storage
- persistent and reliable system state

---

## Week 1 Goal

The goal is to understand how authentication and database components are structured and how they fit into the overall system.