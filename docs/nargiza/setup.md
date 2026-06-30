# Setup — Identity, Database and Persistence

## Overview

This document describes the setup of the identity and database layer of the system.

> **Current implementation:** The week-by-week sections below preserve project
> history. For a fresh installation, use the root `README.md`,
> `k8s/kustomization.yaml`, and `scripts/setup/init-guacamole-db.sh`. The archived
> single-instance PostgreSQL manifests and custom `app_users` schema are not
> part of the current CNPG deployment.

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

This creates the `group7` realm and Guacamole client on the first startup.
Keycloak deliberately skips startup imports when the realm already exists.
Later realm changes require an explicit migration or offline re-import.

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

---

# High-Availability PostgreSQL with CloudNativePG (Week 7)

## Overview

In Week 7, the single-instance PostgreSQL deployment was replaced with a high-availability cluster using the **CloudNativePG (CNPG)** operator.

A single-pod PostgreSQL deployment does not satisfy the assignment requirement for a high-availability database layer, as it represents a single point of failure. CloudNativePG provides automatic failover, streaming replication, and health management natively within Kubernetes.

---

## Install CloudNativePG Operator

```bash
kubectl apply -f https://raw.githubusercontent.com/cloudnative-pg/cloudnative-pg/release-1.23/releases/cnpg-1.23.0.yaml --server-side
```

The `--server-side` flag is required due to the size of the CNPG CRD annotations.

Verify the operator is running:

```bash
kubectl get pods -n cnpg-system
```

Expected result: `cnpg-controller-manager` pod is in `Running` state.

---

## Create Secrets

CNPG requires credentials in `kubernetes.io/basic-auth` format. Apply the secrets:

```bash
kubectl apply -f k8s/db/postgres/cnpg-secret.yaml
```

This creates two secrets in the `db` namespace:

- `postgres-app-secret` — application user (`postgres_user`)
- `postgres-superuser-secret` — superuser (`postgres`)

---

## Deploy the CNPG Cluster

```bash
kubectl apply -f k8s/db/postgres/cnpg-cluster.yaml --server-side
```

Watch the cluster come up:

```bash
kubectl get cluster -n db -w
```

Expected result:

```
NAME               INSTANCES   READY   STATUS                    PRIMARY
postgres-cluster   3           3       Cluster in healthy state   postgres-cluster-1
```

This may take 2–3 minutes on first run.

---

## Apply Database Schemas

Once the cluster is healthy, apply the required schemas.

**Guacamole schema** (applied to `guacamole_db`):

**Linux/macOS:**
```bash
kubectl exec -i postgres-cluster-1 -n db -- bash -c "PGPASSWORD=strongpassword psql -h 127.0.0.1 -U postgres_user -d guacamole_db" < sql/guacamole-initdb.sql
```

**PowerShell (Windows):**
```powershell
Get-Content sql/guacamole-initdb.sql | kubectl exec -n db -i postgres-cluster-1 -- bash -c "PGPASSWORD=strongpassword psql -h 127.0.0.1 -U postgres_user -d guacamole_db"
```

**Custom application schema** (applied to `postgres_db`):

**Linux/macOS:**
```bash
kubectl exec -i postgres-cluster-1 -n db -- bash -c "PGPASSWORD=strongpassword psql -h 127.0.0.1 -U postgres_user -d postgres_db" < sql/init.sql
```

**PowerShell (Windows):**
```powershell
Get-Content sql/init.sql | kubectl exec -n db -i postgres-cluster-1 -- bash -c "PGPASSWORD=strongpassword psql -h 127.0.0.1 -U postgres_user -d postgres_db"
```

> Note: The `-h 127.0.0.1` flag is required to force TCP authentication inside the pod. Without it, PostgreSQL uses peer authentication which rejects the `postgres_user` login.

---

## Update Keycloak and Guacamole

The existing deployments must be updated to use the new CNPG service endpoint.

Apply the updated configurations:

```bash
kubectl apply -f k8s/auth/keycloak/deployment.yaml
kubectl apply -f k8s/backend/guacamole/guacamole-deployment.yaml
```

Both now connect to:

```
postgres-cluster-rw.db.svc.cluster.local:5432
```

Verify the pods restarted successfully:

```bash
kubectl get pods -n auth
kubectl get pods -n backend
```

---

## Verification

Check cluster health:

```bash
kubectl get cluster -n db
```

Verify Guacamole tables exist in `guacamole_db`:

```bash
kubectl exec -n db -it postgres-cluster-1 -- bash -c "PGPASSWORD=strongpassword psql -h 127.0.0.1 -U postgres_user -d guacamole_db -c '\dt'"
```

Verify custom schema in `postgres_db`:

```bash
kubectl exec -n db -it postgres-cluster-1 -- bash -c "PGPASSWORD=strongpassword psql -h 127.0.0.1 -U postgres_user -d postgres_db -c '\dt'"
```

---

## Summary (Week 7)

In Week 7, PostgreSQL was migrated from a single-pod deployment to a 3-instance high-availability cluster using CloudNativePG.

The cluster provides automatic failover, streaming replication, and persistent storage managed by the CNPG operator. Both Keycloak and Guacamole were updated to connect to the new service endpoint.

This satisfies the assignment requirement for a high-availability database layer.

___

# Keycloak High-Availability Scaling

## Overview

Keycloak was upgraded to a production-ready high-availability deployment with automatic scaling and distributed session caching.

---

## Apply Updated Keycloak Configuration

```bash
kubectl apply -f k8s/auth/keycloak/keycloak-deployment.yaml
kubectl apply -f k8s/auth/keycloak/keycloak-hpa.yaml
kubectl apply -f k8s/auth/keycloak/keycloak-ingress.yaml
```

---

## Verify Deployment

Check that Keycloak pods are running:

```bash
kubectl get pods -n auth
```

Check that the HPA is active:

```bash
kubectl get hpa -n auth
```

Expected result: `keycloak-hpa` with `MINPODS: 2`, `MAXPODS: 3`.

Check the headless service for JGroups clustering:

```bash
kubectl get svc -n auth
```

Expected result: `keycloak-headless` with `ClusterIP: None`.

---

## Verification

Verify that 2 Keycloak pods are running and clustered:

```bash
kubectl logs -n auth deployment/keycloak-deployment | grep -i "joined cluster"
```

Log in to Guacamole from two different browsers and verify that both sessions work correctly — this confirms session sharing between Keycloak pods is functioning.

---

## Summary

Keycloak now runs with a minimum of 2 replicas, scales automatically under load, and shares session state across all instances using Infinispan clustering.

___

# User Synchronization — CronJob Setup

## Overview

A CronJob was configured to automatically synchronize users from Keycloak into
Guacamole and all desktop pods every minute.

---

## Apply RBAC Configuration

```bash
kubectl apply -f k8s/auth/user-sync-rbac.yaml
```

Verify the ServiceAccount and RoleBinding were created:

```bash
kubectl get serviceaccount user-sync-sa -n auth
kubectl get rolebinding user-sync-pod-exec -n backend
```

---

## Deploy CronJob

```bash
kubectl apply -f k8s/auth/keycloak/user-sync.yaml
```

Verify the CronJob is created:

```bash
kubectl get cronjob -n auth
```

---

## Verify Sync

Wait one minute, then check that a Job was created and completed:

```bash
kubectl get jobs -n auth
kubectl logs -n auth job/<job-name>
```

Expected output: `[sync] Done.`

---

## Summary

The CronJob runs every minute and provisions users from Keycloak into Guacamole
and all desktop pods automatically. Tools are installed at container startup on
each run.

---

# Custom User-Sync Service Setup

## Overview

The CronJob was replaced with a continuously running Deployment using a custom
Docker image. This eliminates the tool installation overhead on every run and
reduces the provisioning delay from up to 60 seconds to 30 seconds.

---

## Build the Docker Image

```bash
docker build -t user-sync:latest backend/user-sync/
```

Load the image into the kind cluster:

```bash
kind load docker-image user-sync:latest --name group7-cluster
```

---

## Apply RBAC Configuration

```bash
kubectl apply -f k8s/auth/user-sync-rbac.yaml
```

---

## Deploy the Service

```bash
kubectl apply -f k8s/auth/user-sync-deployment.yaml
```

Verify the pod is running:

```bash
kubectl get pods -n auth -l app=user-sync
```

---

## Verify Sync

Check the logs:

```bash
kubectl logs -n auth -l app=user-sync -f
```

Expected output every 30 seconds:
`[sync] Cycle done, sleeping 30s...`

---

## Summary

The user-sync service runs continuously and provisions users from Keycloak into
Guacamole and all desktop pods within 30 seconds of creation.

---

# Desktop Persistent Home Directory Setup

## Overview

A Persistent Volume Claim is used to persist user home directories across
desktop pod restarts and across multiple pod replicas.

---

## Apply the PVC

```bash
kubectl apply -f k8s/backend/desktop-home-pvc.yaml
```

Verify the PVC is bound:

```bash
kubectl get pvc -n backend
```

Expected result:
`NAME               STATUS   CAPACITY   ACCESS MODES

desktop-home-pvc   Bound    5Gi        RWO`

---

## Apply the Desktop Deployment

```bash
kubectl apply -f k8s/backend/desktop-deployment.yaml
```

Verify the pods are running:

```bash
kubectl get pods -n backend -l app=desktop
```

---

## Verify Persistence

Log in as a user and create a file in the home directory. Reconnect from a
different browser session and verify the file is still present.

```bash
kubectl exec -n backend <desktop-pod> -- ls /home/<username>/
```

---

## Summary

User home directories are stored on a 5Gi persistent volume mounted at `/home`.
Files created during a session survive pod restarts and are visible across all
desktop pod replicas.

---

# PostgreSQL Backup with MinIO

## Overview

Automated daily backups were configured using MinIO as an S3-compatible object
store running inside the cluster. The CloudNativePG operator writes backups
directly to MinIO via the Barman tooling built into CNPG.

This adds a second layer of data protection on top of the existing 3-instance
replication:

| Protection | Against |
|---|---|
| CNPG replication (3 instances) | pod crash, node failure |
| MinIO backup | accidental database deletion while the MinIO PVC survives |

---

## Step 1 — Deploy MinIO

Apply all MinIO resources:

```bash
kubectl apply -f k8s/db/minio/minio-secret.yaml
kubectl apply -f k8s/db/minio/minio-pvc.yaml
kubectl apply -f k8s/db/minio/minio-deployment.yaml
kubectl apply -f k8s/db/minio/minio-service.yaml
```

Verify MinIO is running:

```bash
kubectl get pods -n db -l app=minio
```

Expected result: `minio-deployment-xxx` pod in `Running` state.

---

## Step 2 — Create the Backup Bucket

Run the init Job to create the `cnpg-backup` bucket inside MinIO:

```bash
kubectl apply -f k8s/db/minio/minio-init-job.yaml
```

Wait for the Job to complete:

```bash
kubectl wait --for=condition=complete job/minio-init -n db --timeout=60s
```

Check the Job logs:

```bash
kubectl logs -n db job/minio-init
```

Expected output:

```
Bucket cnpg-backup ready.
```

---

## Step 3 — Apply the CNPG Cluster with Backup Config

The `cnpg-cluster.yaml` already contains the `backup` section pointing to
MinIO. Apply it:

```bash
kubectl apply -f k8s/db/postgres/cnpg-cluster.yaml --server-side
```

The relevant backup configuration inside the file:

```yaml
backup:
  retentionPolicy: "7d"
  barmanObjectStore:
    destinationPath: s3://cnpg-backup/
    endpointURL: http://minio-service.db.svc.cluster.local:9000
    s3Credentials:
      accessKeyId:
        name: minio-secret
        key: ACCESS_KEY
      secretAccessKey:
        name: minio-secret
        key: SECRET_KEY
```

---

## Step 4 — Enable Scheduled Backups

Apply the ScheduledBackup resource:

```bash
kubectl apply -f k8s/db/postgres/cnpg-scheduled-backup.yaml
```

This triggers an immediate backup and schedules daily backups at 02:00.

Verify the first backup completed:

```bash
kubectl get backup -n db
```

Expected result:

```
NAME                          CLUSTER            STATUS      STARTED   STOPPED
postgres-cluster-backup-xxx   postgres-cluster   completed   ...       ...
```

---

## Deploy Order Summary

The correct order to apply all db resources:

```bash
# 1. Secrets and storage
kubectl apply -f k8s/db/minio/minio-secret.yaml
kubectl apply -f k8s/db/minio/minio-pvc.yaml
kubectl apply -f k8s/db/postgres/cnpg-secret.yaml

# 2. MinIO
kubectl apply -f k8s/db/minio/minio-deployment.yaml
kubectl apply -f k8s/db/minio/minio-service.yaml

# 3. Create backup bucket
kubectl apply -f k8s/db/minio/minio-init-job.yaml
kubectl wait --for=condition=complete job/minio-init -n db --timeout=60s

# 4. PostgreSQL cluster
kubectl apply -f k8s/db/postgres/cnpg-cluster.yaml --server-side

# 5. Scheduled backup
kubectl apply -f k8s/db/postgres/cnpg-scheduled-backup.yaml
```

---

## Summary

PostgreSQL backups are automated. MinIO runs inside the same cluster and acts
as an S3-compatible store. CNPG writes a full backup every night at 02:00 and
continuously archives WAL files. Backups are retained for 7 days. This supports
point-in-time recovery only while the MinIO PVC survives; it does not protect
against loss of the kind host or the entire cluster. A production deployment
must use an external object store and test restoration regularly.

___

