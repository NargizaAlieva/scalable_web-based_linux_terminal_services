# Database Structure

## Overview

This document describes the current database structure of the project.

The database layer runs in the `db` namespace and is based on PostgreSQL managed
by CloudNativePG (CNPG). It stores data for Keycloak and Guacamole and provides
persistent storage for the system.

The current database structure includes:

- a 3-instance CloudNativePG PostgreSQL cluster
- one primary PostgreSQL instance and two replicas
- automatic failover
- persistent storage for each PostgreSQL instance
- Keycloak and Guacamole databases in the same PostgreSQL cluster
- MinIO-based backup storage
- an isolated recovery manifest
- shared persistent home directories for desktop users through NFS/RWX storage

The older single-pod PostgreSQL deployment and the old custom
`app_users` / `connection_config` schema are historical. They are not the main
database structure of the current implementation.

---

# Current PostgreSQL Structure

## Namespace

PostgreSQL runs in the Kubernetes namespace:

```text
db
```

---

## Main Directory

The PostgreSQL manifests are stored in:

```text
k8s/db/postgres/
```

Important current files:

| File | Purpose |
|---|---|
| `cnpg-cluster.yaml` | Defines the 3-instance CloudNativePG PostgreSQL cluster |
| `cnpg-secret.yaml` | Contains PostgreSQL credentials in CNPG-compatible Secret format |
| `cnpg-scheduled-backup.yaml` | Defines the scheduled backup configuration |
| `cnpg-recovery-example.yaml` | Defines an isolated recovery test cluster |

Older files such as `deployment.yaml`, `service.yaml`, and `pvc.yaml` belonged
to the previous single-instance PostgreSQL setup. In the current setup, these
are replaced by the CNPG `Cluster` resource.

---

## Main Kubernetes Resources

The current database layer uses the following resources:

| Resource | Purpose |
|---|---|
| CloudNativePG `Cluster` | Manages PostgreSQL pods, replication, failover, and storage |
| Kubernetes `Secret` | Stores database credentials |
| PersistentVolumeClaims | Store PostgreSQL data for each CNPG instance |
| CNPG Services | Provide stable DNS names for read-write and read-only access |
| ScheduledBackup | Creates automatic PostgreSQL backups |
| Backup object | Represents completed CNPG backups |

---

# High-Availability Database Structure

## Overview

The database layer was migrated from a single PostgreSQL pod to a 3-instance
CloudNativePG cluster.

The reason for this change is that a single PostgreSQL pod is a single point of
failure. With CNPG, the database can continue working after a pod failure because
another replica can be promoted to primary.

---

## Cluster Architecture

The PostgreSQL cluster has three instances:

| Instance type | Role |
|---|---|
| Primary | Handles read and write traffic |
| Replica 1 | Receives streaming replication from the primary |
| Replica 2 | Receives streaming replication from the primary |

CloudNativePG monitors the cluster and performs failover automatically.

If the current primary fails, CNPG promotes one of the replicas to become the
new primary.

---

## Service Endpoints

CloudNativePG automatically creates internal services for the cluster.

| Service | DNS name | Purpose |
|---|---|---|
| Read-write service | `postgres-cluster-rw.db.svc.cluster.local` | Used by Keycloak and Guacamole |
| Read-only service | `postgres-cluster-ro.db.svc.cluster.local` | Available for read-only workloads |

The application components use the read-write service because they need to write
data.

---

## Updated Component Connections

The old single-pod PostgreSQL service was replaced with the CNPG read-write
service.

| Component | Old hostname | Current hostname |
|---|---|---|
| Keycloak | `postgres-service.db.svc.cluster.local` | `postgres-cluster-rw.db.svc.cluster.local` |
| Guacamole | `postgres-service.db.svc.cluster.local` | `postgres-cluster-rw.db.svc.cluster.local` |

This means Keycloak and Guacamole do not connect to a specific PostgreSQL pod.
They connect to the CNPG service, which points to the current primary.

---

## Persistence

Each PostgreSQL instance has its own persistent volume.

The volumes are managed by CloudNativePG. Data survives:

- pod restarts
- pod recreation
- failover
- rescheduling to another node

The current storage size per PostgreSQL instance is:

```text
1Gi
```

---

# Databases and Stored Data

## Current Databases

Both main application databases are hosted in the same CNPG cluster.

| Database | Used by | Purpose |
|---|---|---|
| `postgres_db` | Keycloak / project database | Stores Keycloak and project-related data |
| `guacamole_db` | Guacamole | Stores Guacamole users, entities, connections, permissions, and session data |

`guacamole_db` is created during database initialization and then prepared with
the Guacamole SQL schema.

---

## Keycloak Data

Keycloak stores its own internal schema in PostgreSQL.

This includes:

- realm data
- users
- roles
- clients
- sessions
- authentication-related metadata
- clustering metadata used by `jdbc-ping`

The project does not manually create Keycloak's internal tables. Keycloak manages
them itself.

---

## Guacamole Data

Guacamole stores its data in:

```text
guacamole_db
```

The Guacamole schema is initialized from the Guacamole SQL setup files.

Typical stored data includes:

- Guacamole users and entities
- connections
- permissions
- connection groups
- session history
- configuration data used by Guacamole

---

## Historical Custom Schema

Earlier documentation described a custom schema with:

- `app_users`
- `connection_config`
- custom ENUM `protocol_type`

That schema was useful during the early design stage, but it is not the main
schema in the current CNPG deployment.

The current implementation instead uses:

- Keycloak's own database schema
- Guacamole's official database schema
- setup scripts for initialization

So the old `app_users` and `connection_config` tables should be treated as
historical notes, not as the current database model.

---

# Database Secrets

## Overview

Database credentials are stored as Kubernetes Secrets.

The current setup uses generated Secrets instead of hardcoded passwords.

Secrets are created by:

```bash
scripts/setup/configure-secrets.sh
```

---

## Main Secrets

| Secret | Purpose |
|---|---|
| `postgres-app-secret` | Credentials for the application user `postgres_user` |
| `postgres-superuser-secret` | Credentials for the PostgreSQL superuser `postgres` |
| `minio-secret` | Credentials used by CNPG to access MinIO backup storage |

Passwords should be read from Secrets when needed.

Example:

```bash
APP_PASSWORD="$(kubectl get secret postgres-app-secret -n db -o jsonpath='{.data.password}' | base64 -d)"
```

---

# Database Verification

## Check CNPG Cluster

```bash
kubectl get cluster -n db
```

Expected result:

- `postgres-cluster` exists
- 3 instances are ready
- the cluster is healthy
- a current primary is selected

---

## Check PostgreSQL Pods

```bash
kubectl get pods -n db
```

Expected result:

- 3 PostgreSQL pods are running
- the pods belong to the CNPG cluster

---

## Get Current Primary

```bash
PRIMARY="$(kubectl get cluster postgres-cluster -n db -o jsonpath='{.status.currentPrimary}')"
```

---

## Get Application Password

```bash
APP_PASSWORD="$(kubectl get secret postgres-app-secret -n db -o jsonpath='{.data.password}' | base64 -d)"
```

---

## Verify Guacamole Tables

```bash
kubectl exec -n db "$PRIMARY" -- env PGPASSWORD="$APP_PASSWORD" \
  psql -h 127.0.0.1 -U postgres_user -d guacamole_db -c '\dt'
```

Expected result:

- Guacamole tables are listed
- the application user can access `guacamole_db`
- the Guacamole schema exists

---

## Verify Application Database

```bash
kubectl exec -n db "$PRIMARY" -- env PGPASSWORD="$APP_PASSWORD" \
  psql -h 127.0.0.1 -U postgres_user -d postgres_db -c '\dt'
```

Expected result:

- the connection to `postgres_db` works
- tables are visible if the schema has been initialized

---

# Desktop Persistent Home Directory Structure

## Overview

The desktop layer also needs persistent storage.

Users should not lose their home directory files when a desktop pod restarts or
when the user reconnects to another desktop replica.

For this reason, the desktop layer uses a shared persistent volume.

---

## Directory

The desktop persistence files are located in:

```text
k8s/backend/desktop/
```

Important files:

```text
deployment.yaml
user-home-pvc.yaml
```

---

## PVC Configuration

The current implementation uses an NFS-backed `ReadWriteMany` PVC.

| Property | Value |
|---|---|
| PVC name | `desktop-home-pvc` |
| Namespace | `backend` |
| Access mode | `ReadWriteMany` |
| Storage class | `nfs` |
| Size | `5Gi` |
| Mount path | `/home` |

---

## Why ReadWriteMany Is Needed

Desktop pods are spread across different worker nodes using
`topologySpreadConstraints`.

Because of that, a normal `ReadWriteOnce` PVC is not enough. `ReadWriteOnce`
can only be mounted by one node at a time.

The desktop home directory must be available to multiple desktop pods on
different nodes, so an NFS-backed `ReadWriteMany` PVC is used.

---

## Summary

User home directories are stored outside the desktop container filesystem.

This means:

- files survive pod restarts
- files remain available after reconnecting
- the same home directory can be used across desktop replicas

---

# PostgreSQL Backup Structure

## Overview

Automated PostgreSQL backups are implemented with MinIO.

MinIO runs inside the `db` namespace and provides an S3-compatible object store.
CloudNativePG writes backups to MinIO using its built-in Barman support.

---

## MinIO Directory Structure

MinIO manifests are located in:

```text
k8s/db/minio/
```

Important files:

| File | Purpose |
|---|---|
| `minio-secret.yaml` | MinIO credentials |
| `minio-pvc.yaml` | Persistent storage for MinIO data |
| `minio-deployment.yaml` | MinIO server |
| `minio-service.yaml` | Internal MinIO service on port 9000 |
| `minio-init-job.yaml` | Creates the `cnpg-backup` bucket |

---

## Backup-Related PostgreSQL Files

Backup-related PostgreSQL files are located in:

```text
k8s/db/postgres/
```

| File | Purpose |
|---|---|
| `cnpg-cluster.yaml` | Contains the `barmanObjectStore` backup configuration |
| `cnpg-scheduled-backup.yaml` | Creates scheduled backups |
| `cnpg-recovery-example.yaml` | Defines an isolated restore test cluster |

---

## MinIO Backup Target

The backup target is:

```text
s3://cnpg-backup/
```

The MinIO endpoint is (TLS, verified against the `minio-tls` CA):

```text
https://minio-service.db.svc.cluster.local:9000
```

Credentials are read from:

```text
minio-secret
```

---

## Backup Schedule

Backups are scheduled daily at 02:00.

CloudNativePG uses a six-field cron format:

```text
0 0 2 * * *
```

Backups are retained for:

```text
7 days
```

---

## Backup Protection

| Mechanism | Protects against |
|---|---|
| CNPG replication | PostgreSQL pod failure or node failure |
| MinIO backup | accidental database deletion if the MinIO PVC survives |

Important limitation:

MinIO runs inside the same kind cluster. This means the backup helps with
database-level recovery, but it does not protect against losing the whole kind
host or cluster.

For a production setup, backups should be copied to an external object store.

---

# Recovery Structure

## Overview

CloudNativePG restores backups into a new cluster instead of overwriting the
running production cluster.

The recovery manifest is:

```text
k8s/db/postgres/cnpg-recovery-example.yaml
```

It is intentionally not included in the production Kustomization.

---

## Recovery Principle

The recovery test creates a separate cluster:

```text
postgres-recovery
```

The production cluster remains:

```text
postgres-cluster
```

Production workloads should not be redirected during a restore test.

If application testing is needed, separate test instances should be configured
to use:

```text
postgres-recovery-rw
```

---

# Network Policy

## Overview

The database namespace also contains a NetworkPolicy.

The file is:

```text
k8s/db/db-networkpolicy.yaml
```

The policy restricts access to PostgreSQL and MinIO.

It allows access from:

- Keycloak
- Guacamole
- the PostgreSQL cluster itself
- backup-related components

This reduces unnecessary access to the database layer.

Known limitation: kind's default CNI (kindnet) does not enforce
NetworkPolicy, so in the local kind cluster these rules are not actually
applied to traffic. The manifests document the intended access model and
become effective on any cluster with a policy-capable CNI (for example
Calico or Cilium).

---

# Summary

The current database structure is based on a CloudNativePG-managed PostgreSQL
cluster.

The structure provides:

- 3 PostgreSQL instances
- one primary and two replicas
- automatic failover
- persistent storage
- stable CNPG service endpoints
- Keycloak and Guacamole database storage
- MinIO-based backups
- an isolated recovery test cluster
- shared persistent desktop home directories through NFS/RWX storage

The old single-pod PostgreSQL deployment and the old custom schema are
historical and are no longer the main database structure.
