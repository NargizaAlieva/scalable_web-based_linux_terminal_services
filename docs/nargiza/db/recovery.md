# PostgreSQL Recovery Test

## Overview

This document describes how the PostgreSQL recovery procedure was tested.

The project uses CloudNativePG for PostgreSQL. CloudNativePG does not restore a
backup by overwriting the running production cluster. Instead, it restores the
backup into a separate PostgreSQL cluster.

For this reason, the recovery manifest is kept as a test/example manifest and is
not included in the production `kustomization.yaml`.

---

## Important Note

The recovery cluster is only used for testing backup restoration.

Production workloads must not be redirected to the recovery cluster during this
test. If login or application testing is required, separate test application
instances should be deployed and configured to use:

```text
postgres-recovery-rw
```

This avoids changing or breaking the running production environment.

---

## Prerequisites

Before starting the recovery test, the following conditions must be true:

- `postgres-scheduled-backup` has created at least one completed backup.
- MinIO is running.
- The `cnpg-backup` bucket exists in MinIO.
- `scripts/setup/configure-secrets.sh` has created the required database Secrets.
- The recovery manifest exists:

```text
k8s/db/postgres/cnpg-recovery-example.yaml
```

---

## Create the Recovery Cluster

Apply the recovery manifest:

```bash
kubectl apply -f k8s/db/postgres/cnpg-recovery-example.yaml
```

Wait until the recovery cluster is ready:

```bash
kubectl wait --for=condition=Ready cluster/postgres-recovery -n db --timeout=600s
```

Check the cluster status:

```bash
kubectl get cluster postgres-recovery -n db
```

Expected result:

- the `postgres-recovery` cluster is created
- the cluster reaches the `Ready` condition
- CloudNativePG selects a current primary instance

---

## Get Recovery Cluster and Secret Values

Store the recovery primary pod name:

```bash
RECOVERY_PRIMARY="$(kubectl get cluster postgres-recovery -n db -o jsonpath='{.status.currentPrimary}')"
```

Read the superuser password from the Kubernetes Secret:

```bash
SUPER_PASSWORD="$(kubectl get secret postgres-superuser-secret -n db -o jsonpath='{.data.password}' | base64 -d)"
```

Read the application user password from the Kubernetes Secret:

```bash
APP_PASSWORD="$(kubectl get secret postgres-app-secret -n db -o jsonpath='{.data.password}' | base64 -d)"
```

---

## Verify Restored Databases

List the restored databases:

```bash
kubectl exec -n db "$RECOVERY_PRIMARY" -- env PGPASSWORD="$SUPER_PASSWORD"   psql -h 127.0.0.1 -U postgres -d postgres -c '\l'
```

Expected result:

- `postgres_db` is present
- `guacamole_db` is present

---

## Important Password Note for `postgres_user`

The recovery manifest explicitly uses the current superuser Secret:

```yaml
superuserSecret:
  name: postgres-superuser-secret
```

Because of that, CloudNativePG synchronizes the restored cluster's superuser
password with the current `postgres-superuser-secret` during bootstrap. This is
why the `SUPER_PASSWORD` step works for the restored cluster.

The application user `postgres_user` is different. In a recovery bootstrap, the
cluster is restored from backup with the role passwords that existed at backup
time. The current `postgres-app-secret` is not automatically re-applied to the
restored `postgres_user` role.

This matters if `scripts/setup/configure-secrets.sh` was run again after the
backup was created. That script may generate a new application password, so the
current `postgres-app-secret` may no longer match the password stored in the
recovered database.

If the `postgres_user` login fails during the table verification step, it does
not automatically mean the restore failed. It can also mean that the application
password changed after the backup.

---

## Verify Guacamole Tables

Check that the Guacamole database contains tables:

```bash
kubectl exec -n db "$RECOVERY_PRIMARY" -- env PGPASSWORD="$APP_PASSWORD"   psql -h 127.0.0.1 -U postgres_user -d guacamole_db -c '\dt'
```

Expected result:

- Guacamole tables are listed
- the restored database is not empty
- application data was restored from the backup

If the command fails with an authentication error, verify the restored database
content with the superuser instead:

```bash
kubectl exec -n db "$RECOVERY_PRIMARY" -- env PGPASSWORD="$SUPER_PASSWORD" \
  psql -h 127.0.0.1 -U postgres -d guacamole_db -c '\dt'
```

Expected result:

- Guacamole tables are listed
- this confirms that the database was restored
- the failure with `postgres_user` was likely caused by password rotation after
  the backup was created

Optional fix for an isolated recovery test environment:

```bash
kubectl exec -n db "$RECOVERY_PRIMARY" -- env PGPASSWORD="$SUPER_PASSWORD" \
  psql -h 127.0.0.1 -U postgres -d guacamole_db \
  -c "ALTER USER postgres_user WITH PASSWORD '<current-app-password>';"
```

Use this only for the isolated recovery cluster, not as part of the normal
production restore validation.

---

## Optional Application Test

User login should only be tested against the recovery database if separate test
application instances are deployed.

Do not point the running production workloads to the recovery database during
this test.

For an isolated application test, the test application should use:

```text
postgres-recovery-rw
```

Expected result:

- the test application connects to the recovery database
- Guacamole data is available from the restored cluster
- production workloads continue using the original PostgreSQL cluster

---

## Cleanup

After the recovery evidence has been collected, remove the isolated recovery
cluster:

```bash
kubectl delete -f k8s/db/postgres/cnpg-recovery-example.yaml
```

Expected result:

- the `postgres-recovery` cluster is deleted
- the production PostgreSQL cluster remains unchanged
- the backup data in MinIO remains available

---

## Limitation

In this project, MinIO runs inside the same kind cluster.

This means the test proves that PostgreSQL can be restored from a CloudNativePG
backup, but it does not protect against losing the whole kind host or local
cluster.

For a real production setup, backups should be copied to an external object
store, for example an external S3-compatible bucket.

---

## Summary

The recovery test validates that:

- CloudNativePG can restore PostgreSQL into a separate cluster
- both application databases are restored
- Guacamole tables are present after recovery
- production workloads are not modified during the restore test
- the recovery cluster can be removed after validation

This confirms that the backup and restore process works for database-level
recovery in the current project environment.
