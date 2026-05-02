# Setup — Identity, Database and Persistence

## Overview

This document describes the setup of the identity and database layer of the system.

This layer is responsible for user authentication and persistent data storage. It includes the deployment of PostgreSQL and the preparation for integrating an authentication service (Keycloak).

The setup assumes that the Kubernetes cluster and base infrastructure are already configured.

---

## Concept (Week 1)

The system separates authentication and data storage into dedicated components:

- **Keycloak** is used as the centralized identity provider responsible for authentication and access control.
- **PostgreSQL** is used as the relational database for storing user data, configuration, and authentication-related information.

This separation improves modularity, scalability, and maintainability of the system.

---

## Setup Instructions

### Deploy PostgreSQL

```bash
kubectl apply -f k8s/db/postgres/
kubectl get pods -n db
```

Ensure that the `db` namespace exists and that the PostgreSQL pod is in the Running state.

Expected result: PostgreSQL pod is in `Running` state.

### Execute Database Schema

**Linux/macOS:**
```bash
kubectl exec -i <postgres-pod> -n db -- psql -U postgres_user -d postgres_db < k8s/db/postgres/init.sql
```

**PowerShell (Windows):**
```bash
Get-Content .\k8s\db\postgres\init.sql | kubectl exec -i <postgres-pod> -n db -- psql -U postgres_user -d postgres_db
```

Replace <postgres-pod> with the actual pod name from:

`kubectl get pods -n db`

### (Optional) Run Validation

**Linux/macOS:**
```bash
kubectl exec -i <postgres-pod> -n db -- psql -U postgres_user -d postgres_db < k8s/db/postgres/validation.sql
```

**PowerShell (Windows):**
```bash
Get-Content .\k8s\db\postgres\validation.sql | kubectl exec -i <postgres-pod> -n db -- psql -U postgres_user -d postgres_db
```

This step verifies that database operations execute successfully.

---

## Keycloak Preparation

The authentication service (Keycloak) will be deployed in the `auth` namespace and configured to use PostgreSQL as its data source.

At this stage, the focus is on preparing the database layer for integration.

---

## Verification

To verify the setup:

- Check that the PostgreSQL pod is running:

```bash
kubectl get pods -n db
```

- Check that the PostgreSQL service is available:

```bash
kubectl get svc -n db
```

- Verify that the database schema has been applied (tables exist)

---

## Summary

In this phase, the database layer was deployed and prepared for use within the Kubernetes cluster.

PostgreSQL is fully operational, and the database schema has been initialized and validated.

This setup provides the foundation for integrating authentication and ensuring persistent data storage in later stages.

---

# Keycloak Setup (Week 4)

## Deploy Keycloak

Apply Kubernetes configuration:

```bash
kubectl apply -f k8s/auth/keycloak/
```

## Verify Deployment

Check that the pod is running:

```bash
kubectl get pods -n auth
```

Check that the service is created:

```bash
kubectl get pods -n auth
```

---

## Access Keycloak

Use port-forwarding:

```bash
kubectl port-forward -n auth svc/keycloak-service 8080:8080
```

Open in browser: http://localhost:8080

---

## Admin Login

Login to Keycloak Admin Console:

Username: admin
Password: admin123