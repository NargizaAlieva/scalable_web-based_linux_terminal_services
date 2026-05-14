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

---

# Keycloak–Guacamole Setup (Week 5)

## Create Keycloak Client

In the Keycloak Admin Console:

1. Open the `group7` realm
2. Go to **Clients → Create Client**
3. Set:

- Client ID: `guacamole`
- Client Type: OpenID Connect
- Authentication Flow: Standard Flow

4. Configure:

- Valid Redirect URI: `http://localhost:8081/guacamole/*`
- Web Origin: `http://localhost:8081`

5. Save the client and copy the **Client Secret**

---


## Configure Kubernetes Secret

Create a Secret to store the client secret:

```bash
kubectl create secret generic guacamole-oidc-secret \
  --from-literal=OPENID_CLIENT_SECRET=<your-client-secret> \
  -n backend
```

This ensures sensitive data is not stored in plain text.

---

## Deploy Guacamole with OIDC

Apply Guacamole configuration:

```bash
kubectl apply -f k8s/backend/guacamole/
```

```bash
kubectl get pods -n backend
```

---

## Port Forwarding

Start port-forwarding for both services:

```bash
kubectl port-forward -n auth svc/keycloak-service 8080:8080
```

```bash
kubectl port-forward -n backend svc/guacamole-service 8081:8080
```

---

## Access Guacamole

Open in browser: http://localhost:8081/guacamole/

You will be redirected to Keycloak for login.

---

## Verification
- Login using a Keycloak user (e.g., nargiza)
- After login, you should be redirected back to Guacamole
- Verify that login succeeds without using local credentials

---

## Automatic Realm Import

To ensure reproducibility after redeployment, the exported Keycloak realm configuration is mounted into the container using a Kubernetes ConfigMap.

Apply the ConfigMap:

```bash
kubectl apply -f k8s/auth/keycloak/realm-configmap.yaml
```

Keycloak is started with automatic realm import enabled:

```yaml
args:
  - start-dev
  - --import-realm
```

This restores the group7 realm and guacamole client configuration automatically during startup.

---

# PostgreSQL Persistence Setup (Week 6)

## Persistent Volume Claim

Create the Persistent Volume Claim:

```bash
kubectl apply -f k8s/db/postgres/pvc.yaml
```

Verify that the PVC is successfully created:

```bash
kubectl get pvc -n db
```

Expected result:

- postgres-pvc status is Bound

---

## PostgreSQL Deployment with Persistent Storage

Apply the updated PostgreSQL deployment:

```bash
kubectl apply -f k8s/db/postgres/deployment.yaml
```

Verify that the pod starts correctly:

```bash
kubectl get pods -n db
```

Expected result:

PostgreSQL pod is in Running state

---

## Volume Configuration

The PostgreSQL deployment mounts the PVC at:

```text
/var/lib/postgresql/data
```

The PostgreSQL data directory is configured using:

```text
PGDATA=/var/lib/postgresql/data/pgdata
```

This ensures that database files are stored on persistent storage instead of the container filesystem.

---

## Restore Database Backup (Optional)

To restore previously exported Keycloak and Guacamole data:

### Linux/macOS
```bash
kubectl exec -i <postgres-pod> -n db -- psql -U postgres_user -d postgres_db < postgres_db_backup.sql
```
### PowerShell (Windows)
```bash
Get-Content .\postgres_db_backup.sql | kubectl exec -i -n db deployment/postgres-deployment -- psql -U postgres_user 
```

---

## Persistence Verification

Restart the PostgreSQL pod:

```bash
kubectl delete pod -n db -l app=postgres
```

After the pod restarts, verify that the data still exists:

```bash
kubectl exec -it -n db deployment/postgres-deployment -- psql -U postgres_user -d postgres_db
```

Example validation queries:

```bash
SELECT name FROM realm;
SELECT username FROM user_entity;
```

If the data is still present after restart, persistence is functioning correctly.

---

## Summary (Week 6)

In Week 6, persistent storage was successfully configured for PostgreSQL using a Persistent Volume Claim.

The database now preserves authentication and configuration data even after pod recreation or restart.