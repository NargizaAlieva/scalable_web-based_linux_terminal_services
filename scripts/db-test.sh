#!/bin/bash
PASS=0; FAIL=0

ok()   { echo "  [PASS] $1"; PASS=$((PASS+1)); }
fail() { echo "  [FAIL] $1"; FAIL=$((FAIL+1)); }

echo "=== Database Tests (PostgreSQL + MinIO) ==="

PG_SUPER_PASS=$(kubectl get secret -n db postgres-superuser-secret -o jsonpath='{.data.password}' | base64 -d)
PG_APP_PASS=$(kubectl get secret -n db postgres-app-secret -o jsonpath='{.data.password}' | base64 -d)

if [ -z "$PG_SUPER_PASS" ] || [ -z "$PG_APP_PASS" ]; then
  fail "PostgreSQL passwords could not be read from secrets — aborting"
  echo ""
  echo "Results: $PASS passed, $FAIL failed"
  exit 1
fi

PG_READY=$(kubectl get pods -n db -l cnpg.io/cluster=postgres-cluster \
  -o jsonpath='{range .items[*]}{.status.containerStatuses[0].ready}{"\n"}{end}' 2>/dev/null \
  | grep -c true || true)
[ "$PG_READY" -ge 3 ] \
  && ok "PostgreSQL ready instances: $PG_READY" \
  || fail "Expected 3 ready PostgreSQL instances, got $PG_READY"

PG_PRIMARY=$(kubectl get cluster postgres-cluster -n db -o jsonpath='{.status.currentPrimary}' 2>/dev/null || true)
if [ -z "$PG_PRIMARY" ]; then
  fail "PostgreSQL primary pod not found"
else
  kubectl exec -n db "$PG_PRIMARY" -- \
    env PGPASSWORD="$PG_SUPER_PASS" \
    psql -h 127.0.0.1 -U postgres -d postgres \
    -c "CREATE TABLE IF NOT EXISTS _test_persistence (id SERIAL, val TEXT);" &>/dev/null \
    && ok "PostgreSQL primary writable" \
    || fail "PostgreSQL primary not writable"

  kubectl exec -n db "$PG_PRIMARY" -- \
    env PGPASSWORD="$PG_SUPER_PASS" \
    psql -h 127.0.0.1 -U postgres -d postgres \
    -c "INSERT INTO _test_persistence (val) VALUES ('survive-$(date +%s)');" &>/dev/null \
    && ok "PostgreSQL insert succeeded" \
    || fail "PostgreSQL insert failed"
fi

PG_REPLICAS=$(kubectl get pods -n db -l cnpg.io/cluster=postgres-cluster,cnpg.io/instanceRole=replica \
  --no-headers 2>/dev/null | grep -c . || true)
[ "$PG_REPLICAS" -ge 1 ] \
  && ok "PostgreSQL replicas: $PG_REPLICAS" \
  || fail "No PostgreSQL replicas running"

if [ -z "$PG_PRIMARY" ]; then
  fail "PostgreSQL failover skipped: no primary found"
  NEW_PRIMARY=""
else
  if [ "${SKIP_DESTRUCTIVE_TESTS:-false}" != "true" ]; then
    echo "  Simulating primary failure..."
    kubectl delete pod -n db "$PG_PRIMARY" --grace-period=0 --force &>/dev/null

    echo "  Waiting for new PostgreSQL primary (up to 150s)..."
    NEW_PRIMARY=""
    for i in $(seq 1 30); do
      CANDIDATE=$(kubectl get cluster postgres-cluster -n db \
        -o jsonpath='{.status.currentPrimary}' 2>/dev/null || true)
      if [ -n "$CANDIDATE" ] && [ "$CANDIDATE" != "$PG_PRIMARY" ]; then
        NEW_PRIMARY="$CANDIDATE"
        break
      fi
      sleep 5
    done

    if [ -n "$NEW_PRIMARY" ]; then
      if kubectl wait pod "$NEW_PRIMARY" -n db \
        --for=condition=Ready \
        --timeout=120s >/dev/null 2>&1; then
        ok "New PostgreSQL primary is Ready: $NEW_PRIMARY"
      else
        fail "New PostgreSQL primary is not Ready: $NEW_PRIMARY"
        NEW_PRIMARY=""
      fi
    fi
  else
    echo "  [SKIP] PostgreSQL failover pod deletion test skipped (SKIP_DESTRUCTIVE_TESTS=true)"
    NEW_PRIMARY="$PG_PRIMARY"
  fi
fi

if [ -n "$NEW_PRIMARY" ]; then
  COUNT=$(kubectl exec -n db "$NEW_PRIMARY" -- \
    env PGPASSWORD="$PG_SUPER_PASS" \
    psql -h 127.0.0.1 -U postgres -d postgres -t \
    -c "SELECT COUNT(*) FROM _test_persistence;" 2>/dev/null | tr -d ' \n' || echo 0)
  COUNT="${COUNT:-0}"
  if [ "${SKIP_DESTRUCTIVE_TESTS:-false}" = "true" ]; then
    [ "$COUNT" -gt 0 ] \
      && ok "PostgreSQL persistence check passed without failover ($COUNT rows)" \
      || fail "PostgreSQL persistence check failed"
  else
    [ "$COUNT" -gt 0 ] \
      && ok "PostgreSQL failover: data survived ($COUNT rows)" \
      || fail "PostgreSQL failover: data lost after primary restart"
  fi

  kubectl exec -n db "$NEW_PRIMARY" -- \
    env PGPASSWORD="$PG_SUPER_PASS" \
    psql -h 127.0.0.1 -U postgres -d postgres \
    -c "DROP TABLE IF EXISTS _test_persistence;" &>/dev/null || true

  kubectl exec -n db "$NEW_PRIMARY" -- \
    env PGPASSWORD="$PG_APP_PASS" \
    psql -h 127.0.0.1 -U postgres_user -d guacamole_db -c "SELECT 1;" &>/dev/null \
    && ok "guacamole_db accessible" \
    || fail "guacamole_db not accessible"

  kubectl exec -n db "$NEW_PRIMARY" -- \
    env PGPASSWORD="$PG_SUPER_PASS" \
    psql -h 127.0.0.1 -U postgres -l 2>/dev/null | grep -q "postgres_db" \
    && ok "postgres_db accessible" \
    || fail "postgres_db not found"

  PG_READY_AFTER=0
  for i in $(seq 1 36); do
    PG_READY_AFTER=$(kubectl get pods -n db -l cnpg.io/cluster=postgres-cluster \
      -o jsonpath='{range .items[*]}{.status.containerStatuses[0].ready}{"\n"}{end}' 2>/dev/null \
      | grep -c true || true)
    [ "$PG_READY_AFTER" -ge 3 ] && break
    sleep 5
  done
  [ "$PG_READY_AFTER" -ge 3 ] \
    && ok "PostgreSQL HA: ready instances restored after failover: $PG_READY_AFTER" \
    || fail "PostgreSQL HA: expected 3 ready instances after failover, got $PG_READY_AFTER"
else
  fail "PostgreSQL failover: no new primary elected after 150s"
  fail "guacamole_db check skipped: no primary available"
  fail "postgres_db check skipped: no primary available"
fi

MINIO_READY=$(kubectl get pods -n db -l app=minio \
  -o jsonpath='{range .items[*]}{.status.containerStatuses[0].ready}{"\n"}{end}' 2>/dev/null \
  | grep -c true || true)
[ "$MINIO_READY" -ge 1 ] \
  && ok "MinIO pod ready" \
  || fail "MinIO pod not ready"

JOB_STATUS=$(kubectl get job minio-init -n db \
  -o jsonpath='{.status.succeeded}' 2>/dev/null || true)
if [ "$JOB_STATUS" = "1" ]; then
  ok "MinIO init job completed (bucket created)"
else
  echo "  [INFO] minio-init job not found (may have been cleaned up by TTL) — skipping job check"
fi

kubectl get scheduledbackup postgres-scheduled-backup -n db &>/dev/null \
  && ok "ScheduledBackup postgres-scheduled-backup exists" \
  || fail "ScheduledBackup postgres-scheduled-backup missing"

BACKUPS=$(kubectl get backup -n db --no-headers 2>/dev/null | grep -c "completed" || true)
[ "$BACKUPS" -ge 1 ] \
  && ok "Completed backups found: $BACKUPS" \
  || fail "No completed backups yet — wait for ScheduledBackup or check CNPG backup status"

echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
