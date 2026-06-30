# PostgreSQL Recovery Test

CloudNativePG restores into a new cluster rather than overwriting the running
cluster. The recovery manifest is intentionally excluded from the production
Kustomization.

Prerequisites:

- `postgres-scheduled-backup` has at least one completed backup.
- MinIO and the `cnpg-backup` bucket are available.
- `scripts/setup/configure-secrets.sh` has created the database and MinIO Secrets.

Create the isolated recovery cluster:

```bash
kubectl apply -f k8s/db/postgres/cnpg-recovery-example.yaml
kubectl wait --for=condition=Ready cluster/postgres-recovery -n db --timeout=600s
kubectl get cluster postgres-recovery -n db
```

Verify that both application databases were restored:

```bash
RECOVERY_PRIMARY="$(kubectl get cluster postgres-recovery -n db -o jsonpath='{.status.currentPrimary}')"
SUPER_PASSWORD="$(kubectl get secret postgres-superuser-secret -n db -o jsonpath='{.data.password}' | base64 -d)"
APP_PASSWORD="$(kubectl get secret postgres-app-secret -n db -o jsonpath='{.data.password}' | base64 -d)"
kubectl exec -n db "$RECOVERY_PRIMARY" -- env PGPASSWORD="$SUPER_PASSWORD" \
  psql -h 127.0.0.1 -U postgres -d postgres -c '\l'
kubectl exec -n db "$RECOVERY_PRIMARY" -- env PGPASSWORD="$APP_PASSWORD" \
  psql -h 127.0.0.1 -U postgres_user -d guacamole_db -c '\dt'
```

The expected result includes `postgres_db`, `guacamole_db`, and the Guacamole
tables. Test user login through the recovery database only after deploying
separate application instances pointing to `postgres-recovery-rw`; do not
redirect the production workloads during a restore test.

Remove the isolated test cluster after evidence has been collected:

```bash
kubectl delete -f k8s/db/postgres/cnpg-recovery-example.yaml
```

MinIO in this project remains in the same kind cluster. This recovery procedure
tests database restoration, but it does not protect against loss of the kind
host. Production backups must be copied to an external object store.
