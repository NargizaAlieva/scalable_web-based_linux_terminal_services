#!/bin/bash
PASS=0; FAIL=0

ok()   { echo "  [PASS] $1"; PASS=$((PASS+1)); }
fail() { echo "  [FAIL] $1"; FAIL=$((FAIL+1)); }

echo "=== Database Tests (PostgreSQL + MinIO) ==="

# --- Credentials from Kubernetes Secrets ---

PG_SUPER_PASS=$(kubectl get secret -n db postgres-superuser-secret -o jsonpath='{.data.password}' | base64 -d)
PG_APP_PASS=$(kubectl get secret -n db postgres-app-secret -o jsonpath='{.data.password}' | base64 -d)

if [ -z "$PG_SUPER_PASS" ] || [ -z "$PG_APP_PASS" ]; then
  fail "PostgreSQL passwords could not be read from secrets — aborting"
  echo ""
  echo "Results: $PASS passed, $FAIL failed"
  exit 1
fi

# --- Cluster health: all three instances ready ---

PG_READY=$(kubectl get pods -n db -l cnpg.io/cluster=postgres-cluster \
  -o jsonpath='{range .items[*]}{.status.containerStatuses[0].ready}{"\n"}{end}' 2>/dev/null \
  | grep -c true || true)
[ "$PG_READY" -ge 3 ] \
  && ok "PostgreSQL ready instances: $PG_READY" \
  || fail "Expected 3 ready PostgreSQL instances, got $PG_READY"

# --- Write path on the current primary ---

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

# --- Replication ---

PG_REPLICAS=$(kubectl get pods -n db -l cnpg.io/cluster=postgres-cluster,cnpg.io/instanceRole=replica \
  --no-headers 2>/dev/null | grep -c . || true)
[ "$PG_REPLICAS" -ge 1 ] \
  && ok "PostgreSQL replicas: $PG_REPLICAS" \
  || fail "No PostgreSQL replicas running"

# --- Failover: delete the primary, wait for a new one (skippable) ---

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

# --- Post-failover: data survival, both databases, cluster healed ---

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

# --- MinIO backup store ---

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

# --- Backups: schedule exists and at least one completed ---

kubectl get scheduledbackup postgres-scheduled-backup -n db &>/dev/null \
  && ok "ScheduledBackup postgres-scheduled-backup exists" \
  || fail "ScheduledBackup postgres-scheduled-backup missing"

BACKUPS=$(kubectl get backup -n db --no-headers 2>/dev/null | grep -c "completed" || true)
[ "$BACKUPS" -ge 1 ] \
  && ok "Completed backups found: $BACKUPS" \
  || fail "No completed backups yet — wait for ScheduledBackup or check CNPG backup status"

# --- TLS: application connections are encrypted ---

PG_NOW=$(kubectl get cluster postgres-cluster -n db -o jsonpath='{.status.currentPrimary}' 2>/dev/null || true)
if [ -z "$PG_NOW" ]; then
  fail "TLS check skipped: no primary available"
  fail "Guacamole permission check skipped: no primary available"
else
  TLS_ON=$(kubectl exec -n db "$PG_NOW" -- \
    env PGPASSWORD="$PG_SUPER_PASS" \
    psql -h 127.0.0.1 -U postgres -d postgres -tAc \
    "SELECT count(*) FROM pg_stat_ssl s JOIN pg_stat_activity a USING(pid)
     WHERE a.usename='postgres_user' AND s.ssl;" 2>/dev/null | tr -d '[:space:]')
  TLS_OFF=$(kubectl exec -n db "$PG_NOW" -- \
    env PGPASSWORD="$PG_SUPER_PASS" \
    psql -h 127.0.0.1 -U postgres -d postgres -tAc \
    "SELECT count(*) FROM pg_stat_ssl s JOIN pg_stat_activity a USING(pid)
     WHERE a.usename='postgres_user' AND NOT s.ssl;" 2>/dev/null | tr -d '[:space:]')
  if [ "${TLS_ON:-0}" -ge 1 ] && [ "${TLS_OFF:-1}" = "0" ]; then
    ok "TLS: $TLS_ON application connections encrypted, none plaintext"
  else
    fail "TLS: expected encrypted-only app connections (ssl=$TLS_ON, plaintext=$TLS_OFF)"
  fi

# --- Guacamole access chain: all-users has READ on the shared desktop ---

  PERM=$(kubectl exec -n db "$PG_NOW" -- \
    env PGPASSWORD="$PG_APP_PASS" \
    psql -h 127.0.0.1 -U postgres_user -d guacamole_db -tAc \
    "SELECT count(*) FROM guacamole_connection_permission p
     JOIN guacamole_entity e ON e.entity_id = p.entity_id
     JOIN guacamole_connection c ON c.connection_id = p.connection_id
     WHERE e.name='all-users' AND e.type='USER_GROUP'
       AND p.permission='READ' AND c.connection_name='XFCE Desktop';" 2>/dev/null | tr -d '[:space:]')
  [ "${PERM:-0}" -ge 1 ] \
    && ok "Guacamole access chain: all-users group has READ on XFCE Desktop" \
    || fail "Guacamole access chain broken: all-users READ permission missing (rerun scripts/setup/init-guacamole-db.sh)"
fi

# --- WAL archiving is working right now (not just past backups) ---

ARCHIVING=$(kubectl get cluster postgres-cluster -n db \
  -o jsonpath='{.status.conditions[?(@.type=="ContinuousArchiving")].status}' 2>/dev/null || true)
[ "$ARCHIVING" = "True" ] \
  && ok "WAL archiving to MinIO is active (ContinuousArchiving=True)" \
  || fail "WAL archiving is not working (ContinuousArchiving=$ARCHIVING) — check MinIO and the minio-tls secret"

RECOVERY_POINT=$(kubectl get cluster postgres-cluster -n db \
  -o jsonpath='{.status.firstRecoverabilityPoint}' 2>/dev/null || true)
[ -n "$RECOVERY_POINT" ] \
  && ok "Recovery point available since: $RECOVERY_POINT" \
  || fail "No recoverability point — the cluster has no usable backup yet"

# --- Live backup config still uses HTTPS with CA verification ---

LIVE_ENDPOINT=$(kubectl get cluster postgres-cluster -n db \
  -o jsonpath='{.spec.backup.barmanObjectStore.endpointURL}' 2>/dev/null || true)
LIVE_CA=$(kubectl get cluster postgres-cluster -n db \
  -o jsonpath='{.spec.backup.barmanObjectStore.endpointCA.name}' 2>/dev/null || true)
case "$LIVE_ENDPOINT" in
  https://*) [ -n "$LIVE_CA" ] \
    && ok "Live backup endpoint: HTTPS with CA verification ($LIVE_CA)" \
    || fail "Live backup endpoint is HTTPS but endpointCA is missing" ;;
  *) fail "Live backup endpoint is not HTTPS: $LIVE_ENDPOINT" ;;
esac

echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
