#!/bin/bash
set -e
PASS=0; FAIL=0

ok()   { echo "  [PASS] $1"; PASS=$((PASS+1)); }
fail() { echo "  [FAIL] $1"; FAIL=$((FAIL+1)); }

echo "=== Database Tests (PostgreSQL + MinIO) ==="

# PostgreSQL cluster instances
PG_PODS=$(kubectl get pods -n db -l cnpg.io/cluster=postgres-cluster --no-headers | grep -c "Running" || true)
[ "$PG_PODS" -ge 3 ] \
  && ok "PostgreSQL instances running: $PG_PODS" \
  || fail "Expected 3 PostgreSQL instances, got $PG_PODS"

# Primary is writable
PG_PRIMARY=$(kubectl get pod -n db -l cnpg.io/instanceRole=primary --no-headers | awk '{print $1}' | head -1)
if [ -z "$PG_PRIMARY" ]; then
  fail "PostgreSQL primary pod not found"
else
  kubectl exec -n db "$PG_PRIMARY" -- \
    psql -h 127.0.0.1 -U postgres -c "CREATE TABLE IF NOT EXISTS _test_persistence (id SERIAL, val TEXT);" &>/dev/null \
    && ok "PostgreSQL primary writable" \
    || fail "PostgreSQL primary not writable"

  # Insert test data
  kubectl exec -n db "$PG_PRIMARY" -- \
    psql -h 127.0.0.1 -U postgres -c "INSERT INTO _test_persistence (val) VALUES ('survive-$(date +%s)');" &>/dev/null \
    && ok "PostgreSQL insert succeeded" \
    || fail "PostgreSQL insert failed"
fi

# Replica exists
PG_REPLICAS=$(kubectl get pods -n db -l cnpg.io/cluster=postgres-cluster,cnpg.io/instanceRole=replica \
  --no-headers | grep -c "Running" || true)
[ "$PG_REPLICAS" -ge 1 ] \
  && ok "PostgreSQL replicas: $PG_REPLICAS" \
  || fail "No PostgreSQL replicas running"

# Failover: delete primary, verify data survives
echo "  Simulating primary failure..."
kubectl delete pod -n db "$PG_PRIMARY" --grace-period=0 &>/dev/null
sleep 45
NEW_PRIMARY=$(kubectl get pod -n db -l cnpg.io/instanceRole=primary --no-headers | awk '{print $1}' | head -1)
if [ -n "$NEW_PRIMARY" ]; then
  COUNT=$(kubectl exec -n db "$NEW_PRIMARY" -- \
    psql -h 127.0.0.1 -U postgres -t -c "SELECT COUNT(*) FROM _test_persistence;" 2>/dev/null | tr -d ' \n' || echo 0)
  [ "$COUNT" -gt 0 ] \
    && ok "PostgreSQL failover: data survived ($COUNT rows)" \
    || fail "PostgreSQL failover: data lost after primary restart"
else
  fail "PostgreSQL failover: no new primary elected after 45s"
fi

# guacamole_db accessible
if [ -n "$NEW_PRIMARY" ]; then
  kubectl exec -n db "$NEW_PRIMARY" -- \
    psql -h 127.0.0.1 -U postgres_user -d guacamole_db -c "SELECT 1;" &>/dev/null \
    && ok "guacamole_db accessible" \
    || fail "guacamole_db not accessible"

  # keycloak db accessible
  kubectl exec -n db "$NEW_PRIMARY" -- \
    psql -h 127.0.0.1 -U postgres -l 2>/dev/null | grep -q "postgres_db" \
    && ok "keycloak DB (postgres_db) accessible" \
    || fail "keycloak DB (postgres_db) not found"
else
  fail "guacamole_db check skipped: no primary available"
  fail "keycloak DB check skipped: no primary available"
fi

# MinIO pod running
MINIO_POD=$(kubectl get pod -n db -l app=minio --no-headers | grep "Running" | awk '{print $1}' | head -1)
[ -n "$MINIO_POD" ] \
  && ok "MinIO pod running: $MINIO_POD" \
  || fail "MinIO pod not running"

# MinIO bucket exists
if [ -n "$MINIO_POD" ]; then
  kubectl exec -n db "$MINIO_POD" -- \
    sh -c "mc alias set local http://localhost:9000 \$MINIO_ROOT_USER \$MINIO_ROOT_PASSWORD &>/dev/null && mc ls local/cnpg-backup" &>/dev/null \
    && ok "MinIO bucket cnpg-backup exists" \
    || fail "MinIO bucket cnpg-backup missing"
fi

# ScheduledBackup resource exists
kubectl get scheduledbackup -n db &>/dev/null \
  && ok "ScheduledBackup resource exists" \
  || fail "ScheduledBackup missing"

# At least one completed backup
BACKUPS=$(kubectl get backup -n db --no-headers 2>/dev/null | grep -c "completed" || true)
[ "$BACKUPS" -ge 1 ] \
  && ok "Completed backups found: $BACKUPS" \
  || fail "No completed backups found (run: kubectl apply -f k8s/db/postgres/cnpg-scheduled-backup.yaml)"

echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
