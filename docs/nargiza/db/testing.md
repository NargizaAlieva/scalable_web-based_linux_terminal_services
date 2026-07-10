# Database Testing

## Overview

This document describes how the current database layer was tested.

The database layer uses PostgreSQL managed by CloudNativePG (CNPG). The tests
cover:

- PostgreSQL cluster health
- internal database connectivity
- Guacamole and Keycloak database access
- high-availability behavior
- persistence after pod restart and failover
- MinIO backup configuration
- desktop home directory persistence with NFS/RWX storage

Automated database checks are located in:

```text
tests/db/test-db.sh
.gitea/workflows/db-tests.yaml
```

Older tests that used `postgres-service`, a single PostgreSQL pod, or the custom
`app_users` / `connection_config` schema are historical. The current
implementation uses the CNPG cluster and the Keycloak/Guacamole schemas.

---

# PostgreSQL Cluster Verification

## Overview

The first step is to verify that the CloudNativePG cluster is running correctly.

The current PostgreSQL cluster is:

```text
postgres-cluster
```

Namespace:

```text
db
```

---

## Cluster Health Check

Command:

```bash
kubectl get cluster -n db
```

Expected result:

- `postgres-cluster` exists
- `INSTANCES` is `3`
- `READY` is `3`
- cluster status is healthy
- a primary pod is assigned

Example:

```text
NAME               INSTANCES   READY   STATUS                    PRIMARY
postgres-cluster   3           3       Cluster in healthy state   postgres-cluster-1
```

---

## Pod Verification

Command:

```bash
kubectl get pods -n db
```

Expected result:

- 3 PostgreSQL pods are running
- all CNPG PostgreSQL pods are in `Running` state
- no unexpected restarts are observed

---

## Service Verification

Command:

```bash
kubectl get svc -n db
```

Expected result:

- CNPG read-write service exists
- CNPG read-only service exists

Important services:

| Service | Purpose |
|---|---|
| `postgres-cluster-rw` | read-write endpoint, used by Keycloak and Guacamole |
| `postgres-cluster-ro` | read-only endpoint, available for read-only workloads |

Applications should use:

```text
postgres-cluster-rw.db.svc.cluster.local:5432
```

They should not connect to a specific PostgreSQL pod.

---

# Internal Connectivity Testing

## Get Current Primary

Store the current primary pod name:

```bash
PRIMARY="$(kubectl get cluster postgres-cluster -n db -o jsonpath='{.status.currentPrimary}')"
```

---

## Get Database Passwords from Secrets

Read the application user password:

```bash
APP_PASSWORD="$(kubectl get secret postgres-app-secret -n db -o jsonpath='{.data.password}' | base64 -d)"
```

Read the superuser password:

```bash
SUPER_PASSWORD="$(kubectl get secret postgres-superuser-secret -n db -o jsonpath='{.data.password}' | base64 -d)"
```

Passwords must be read from Kubernetes Secrets. They should not be hardcoded in
test commands.

---

## Direct Database Connection Test

Command:

```bash
kubectl exec -n db "$PRIMARY" -- env PGPASSWORD="$APP_PASSWORD" \
  psql -h 127.0.0.1 -U postgres_user -d postgres_db -c 'SELECT 1;'
```

Expected result:

```text
 ?column?
----------
        1
```

This confirms that the application user can connect to the database.

---

## Service Connectivity Test

The CNPG read-write service can also be tested from a temporary PostgreSQL
client pod.

Command:

```bash
kubectl run postgres-client --rm -it --image=postgres:17-trixie -n db -- bash
```

Inside the client pod:

```bash
PGPASSWORD="<app-password>" psql \
  -h postgres-cluster-rw.db.svc.cluster.local \
  -U postgres_user \
  -d postgres_db \
  -c 'SELECT 1;'
```

Expected result:

- DNS resolution works
- service routing works
- PostgreSQL accepts the connection
- authentication with the application user succeeds

---

# Schema and Data Verification

## Guacamole Database Verification

Check that Guacamole tables exist:

```bash
kubectl exec -n db "$PRIMARY" -- env PGPASSWORD="$APP_PASSWORD" \
  psql -h 127.0.0.1 -U postgres_user -d guacamole_db -c '\dt'
```

Expected result:

- Guacamole tables are listed
- examples include Guacamole user/entity/connection-related tables
- the Guacamole schema was initialized correctly

---

## Keycloak Database Verification

Keycloak manages its own internal schema. The project does not manually create
Keycloak tables.

To verify that Keycloak data exists, connect to the database used by Keycloak
and check for known Keycloak tables.

Example:

```bash
kubectl exec -n db "$PRIMARY" -- env PGPASSWORD="$APP_PASSWORD" \
  psql -h 127.0.0.1 -U postgres_user -d postgres_db \
  -c "SELECT username FROM user_entity LIMIT 5;"
```

Expected result:

- Keycloak user rows are returned if Keycloak has already initialized the schema
- the query confirms that Keycloak data is stored in PostgreSQL

If Keycloak uses a separate schema or database name in the actual deployment,
run the query against that configured database.

---

## Historical Custom Schema Note

Older validation tests used:

- `app_users`
- `connection_config`
- custom constraints
- custom ENUM `protocol_type`

These tests are historical and are not the main validation for the current CNPG
deployment. The current validation focuses on:

- Keycloak's own schema
- Guacamole's official schema
- CNPG cluster health
- backup and recovery behavior

---

# Persistence Testing

## Overview

Persistence testing verifies that data is not lost when PostgreSQL pods are
restarted or recreated.

In the current CNPG setup, each PostgreSQL instance has its own persistent
volume managed by CloudNativePG.

---

## PVC Verification

Command:

```bash
kubectl get pvc -n db
```

Expected result:

- CNPG-managed PVCs exist for PostgreSQL instances
- PVCs are `Bound`
- each PostgreSQL instance has persistent storage

---

## Data Persistence Test

Create a test table in `postgres_db`:

```bash
kubectl exec -n db "$PRIMARY" -- env PGPASSWORD="$APP_PASSWORD" \
  psql -h 127.0.0.1 -U postgres_user -d postgres_db \
  -c "CREATE TABLE IF NOT EXISTS persistence_test (id SERIAL PRIMARY KEY, note TEXT);"
```

Insert a test row:

```bash
kubectl exec -n db "$PRIMARY" -- env PGPASSWORD="$APP_PASSWORD" \
  psql -h 127.0.0.1 -U postgres_user -d postgres_db \
  -c "INSERT INTO persistence_test (note) VALUES ('data before restart');"
```

Restart one PostgreSQL pod:

```bash
kubectl delete pod -n db "$PRIMARY"
```

Wait for the cluster to become healthy again:

```bash
kubectl get cluster postgres-cluster -n db -w
```

Get the new current primary:

```bash
PRIMARY="$(kubectl get cluster postgres-cluster -n db -o jsonpath='{.status.currentPrimary}')"
```

Verify that the row still exists:

```bash
kubectl exec -n db "$PRIMARY" -- env PGPASSWORD="$APP_PASSWORD" \
  psql -h 127.0.0.1 -U postgres_user -d postgres_db \
  -c "SELECT * FROM persistence_test;"
```

Expected result:

- the test row is still present
- data survived pod deletion and recovery
- CNPG-managed persistent storage works correctly

---

# High-Availability Database Testing

## Overview

This test checks whether the CNPG cluster recovers automatically from pod
failures.

The cluster has:

- 1 primary
- 2 replicas
- automatic failover managed by CNPG

---

## Replica Failure Test

Delete one replica pod.

First check the current primary:

```bash
kubectl get cluster postgres-cluster -n db -o jsonpath='{.status.currentPrimary}'
```

Then delete a pod that is not the primary:

```bash
kubectl delete pod -n db <replica-pod-name>
```

Watch recovery:

```bash
kubectl get pods -n db -w
```

Expected result:

- CNPG recreates the deleted replica
- the cluster remains healthy
- the read-write service continues pointing to the primary
- data is not lost

---

## Primary Failover Test

Find the current primary:

```bash
PRIMARY="$(kubectl get cluster postgres-cluster -n db -o jsonpath='{.status.currentPrimary}')"
```

Delete the primary pod:

```bash
kubectl delete pod -n db "$PRIMARY"
```

Watch the cluster:

```bash
kubectl get cluster postgres-cluster -n db -w
```

Expected result:

- CNPG detects that the primary is gone
- one replica is promoted to primary
- `postgres-cluster-rw` points to the new primary
- the cluster returns to a healthy state

Important note:

A short interruption can happen while CNPG promotes a new primary and
applications reconnect. The test proves automatic recovery and failover, not
guaranteed zero downtime.

---

## Data After Failover Test

After failover, get the new primary:

```bash
NEW_PRIMARY="$(kubectl get cluster postgres-cluster -n db -o jsonpath='{.status.currentPrimary}')"
```

Check the previously inserted test data:

```bash
kubectl exec -n db "$NEW_PRIMARY" -- env PGPASSWORD="$APP_PASSWORD" \
  psql -h 127.0.0.1 -U postgres_user -d postgres_db \
  -c "SELECT * FROM persistence_test;"
```

Expected result:

- the test data is still present
- data survived the primary failover
- replication and persistent storage work correctly

---

# Keycloak and Guacamole Connectivity Testing

## Keycloak Connectivity

Check Keycloak pods:

```bash
kubectl get pods -n auth
```

Expected result:

- Keycloak pods are running
- Keycloak connects to the CNPG read-write endpoint

Optional database check:

```bash
kubectl exec -n db "$PRIMARY" -- env PGPASSWORD="$APP_PASSWORD" \
  psql -h 127.0.0.1 -U postgres_user -d postgres_db \
  -c "SELECT username FROM user_entity LIMIT 5;"
```

Expected result:

- Keycloak user data is available in PostgreSQL
- authentication data remained available after migration to CNPG

---

## Guacamole Connectivity

Check Guacamole pods:

```bash
kubectl get pods -n backend
```

Expected result:

- Guacamole pods are running
- Guacamole connects to the CNPG read-write endpoint
- users can access Guacamole after authentication

Check Guacamole tables:

```bash
kubectl exec -n db "$PRIMARY" -- env PGPASSWORD="$APP_PASSWORD" \
  psql -h 127.0.0.1 -U postgres_user -d guacamole_db -c '\dt'
```

Expected result:

- Guacamole tables are present
- Guacamole database connection works

---

# Desktop Persistent Home Directory Testing

## Overview

This test checks whether desktop user files survive reconnects, pod restarts,
and scheduling across replicas.

The current implementation uses an NFS-backed `ReadWriteMany` PVC.

This is important because desktop pods can run on different worker nodes. A
`ReadWriteOnce` PVC is not enough for that setup.

---

## PVC Verification

Command:

```bash
kubectl get pvc -n backend
```

Expected result:

- `desktop-home-pvc` exists
- status is `Bound`
- access mode is `RWX`
- storage class is `nfs`
- size is `5Gi`

---

## File Persistence Test

Test:

- log in as a user
- create a file in the user's home directory
- disconnect and reconnect

Expected result:

- the file is still present
- home directory content survives reconnects

CLI check:

```bash
kubectl exec -n backend <desktop-pod-name> -- ls /home/<username>/
```

---

## Cross-Replica Consistency Test

Test:

- create a file in the home directory from one desktop session
- connect again through another browser or another desktop pod
- check the same home directory

Expected result:

- the file is visible from both sessions
- replicas share the same `/home` storage

---

## Pod Restart Test

Delete a desktop pod:

```bash
kubectl delete pod -n backend <desktop-pod-name>
```

After the pod is recreated, check the user's home directory:

```bash
kubectl exec -n backend <new-desktop-pod-name> -- ls /home/<username>/
```

Expected result:

- user files are still present
- home directory data survived the pod lifecycle

---

# PostgreSQL Backup Testing

## Overview

This test validates the MinIO-based backup setup.

CloudNativePG writes backups to MinIO using the Barman support built into CNPG.

---

## MinIO Pod Verification

Command:

```bash
kubectl get pods -n db -l app=minio
```

Expected result:

- MinIO pod is in `Running` state

---

## Backup Bucket Verification

Check the MinIO init Job logs:

```bash
kubectl logs -n db job/minio-init
```

Expected output:

```text
Bucket cnpg-backup ready.
```

This confirms that the backup bucket exists.

---

## ScheduledBackup Verification

Command:

```bash
kubectl get scheduledbackup -n db
```

Expected result:

- `postgres-scheduled-backup` exists
- schedule is `0 0 2 * * *`
- the schedule uses CNPG's six-field cron format

---

## Immediate Backup Verification

The ScheduledBackup uses `immediate: true`, so a backup is created when it is
applied.

Command:

```bash
kubectl get backup -n db
```

Expected result:

- at least one backup exists
- backup status is `completed`

Example:

```text
NAME                          CLUSTER            STATUS
postgres-cluster-backup-...    postgres-cluster   completed
```

---

## Recovery Test Reference

The restore-from-backup test is documented separately in
[recovery.md](recovery.md).

The recovery test uses an isolated cluster and does not overwrite the production
database cluster.

---

# Validation Results

The database testing confirms that:

- the CNPG cluster runs with 3 PostgreSQL instances
- the read-write service is available for applications
- Keycloak and Guacamole can use the CNPG database endpoint
- database credentials are read from Secrets
- data survives pod deletion and failover
- CNPG automatically recovers from replica and primary pod failures
- MinIO backups are created successfully
- desktop home directories persist through the NFS/RWX PVC

---

# Summary

The current database layer was validated with CloudNativePG, MinIO backups, and
NFS-backed desktop home persistence.

The tests confirm that the database layer supports:

- internal connectivity
- persistent storage
- high availability
- automatic failover
- backup creation
- recovery testing through a separate manifest
- persistent user home directories for desktop sessions
