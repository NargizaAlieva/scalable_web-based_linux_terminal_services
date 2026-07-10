#!/usr/bin/env bash
set -euo pipefail
PASS=0; FAIL=0

ok()   { echo "  [PASS] $1"; PASS=$((PASS+1)); }
fail() { echo "  [FAIL] $1"; FAIL=$((FAIL+1)); }

echo "=== Guacamole Layer Tests ==="

# ── Pod readiness ─────────────────────────────────────────────────────────────

GUAC_PODS=$(kubectl get pods -n backend -l app=guacamole --no-headers \
  | grep -c "Running" || true)
[ "$GUAC_PODS" -ge 2 ] \
  && ok "Guacamole pods running: $GUAC_PODS (HA)" \
  || fail "Expected >=2 Guacamole pods, got $GUAC_PODS"

GUACD_PODS=$(kubectl get pods -n backend -l app=guacd --no-headers \
  | grep -c "Running" || true)
[ "$GUACD_PODS" -ge 2 ] \
  && ok "guacd pods running: $GUACD_PODS (HA)" \
  || fail "Expected >=2 guacd pods, got $GUACD_PODS"

# ── Service availability ──────────────────────────────────────────────────────

kubectl get service guacamole-service -n backend &>/dev/null \
  && ok "guacamole-service exists" \
  || fail "guacamole-service not found"

kubectl get service guacd -n backend &>/dev/null \
  && ok "guacd service exists" \
  || fail "guacd service not found"

# ── HPA configuration ─────────────────────────────────────────────────────────

kubectl get hpa guacamole-hpa -n backend &>/dev/null \
  && ok "guacamole-hpa exists" \
  || fail "guacamole-hpa missing"

kubectl get hpa guacd-hpa -n backend &>/dev/null \
  && ok "guacd-hpa exists" \
  || fail "guacd-hpa missing"

GUAC_MIN=$(kubectl get hpa guacamole-hpa -n backend \
  -o jsonpath='{.spec.minReplicas}' 2>/dev/null || echo 0)
[ "$GUAC_MIN" -ge 2 ] \
  && ok "guacamole-hpa minReplicas: $GUAC_MIN" \
  || fail "guacamole-hpa minReplicas too low: $GUAC_MIN"

GUACD_MIN=$(kubectl get hpa guacd-hpa -n backend \
  -o jsonpath='{.spec.minReplicas}' 2>/dev/null || echo 0)
[ "$GUACD_MIN" -ge 2 ] \
  && ok "guacd-hpa minReplicas: $GUACD_MIN" \
  || fail "guacd-hpa minReplicas too low: $GUACD_MIN"

# ── Health probe check ────────────────────────────────────────────────────────

GUAC_POD=$(kubectl get pod -n backend -l app=guacamole \
  -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)

if [ -n "$GUAC_POD" ]; then
  READY=$(kubectl get pod "$GUAC_POD" -n backend \
    -o jsonpath='{.status.containerStatuses[0].ready}' 2>/dev/null || echo "false")
  [ "$READY" = "true" ] \
    && ok "Guacamole pod $GUAC_POD is ready" \
    || fail "Guacamole pod $GUAC_POD not ready"

  RAW=$(kubectl exec -n backend "$GUAC_POD" -- \
    curl -s -o /dev/null -w "%{http_code}" http://localhost:8080/guacamole/ \
    2>/dev/null || true)
  STATUS=$(printf '%s' "$RAW" | tr -dc '0-9' | cut -c1-3)
  [ -n "$STATUS" ] || STATUS=000
  [ "$STATUS" = "200" ] || [ "$STATUS" = "302" ] \
    && ok "Guacamole HTTP endpoint → $STATUS" \
    || fail "Guacamole HTTP endpoint → $STATUS (expected 200 or 302)"
else
  fail "No Guacamole pod found"
fi

# ── guacd connectivity from Guacamole ────────────────────────────────────────

if [ -n "$GUAC_POD" ]; then
  kubectl exec -n backend "$GUAC_POD" -- \
    bash -c "exec 3<>/dev/tcp/guacd/4822 && echo open" 2>/dev/null \
    | grep -q "open" \
    && ok "Guacamole → guacd:4822 reachable" \
    || fail "Guacamole → guacd:4822 not reachable"
fi

# ── guacd → desktop connectivity ─────────────────────────────────────────────

GUACD_POD=$(kubectl get pod -n backend -l app=guacd \
  -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)

if [ -n "$GUACD_POD" ]; then
  kubectl exec -n backend "$GUACD_POD" -- \
    sh -c "nc -z desktop-service 3389 2>/dev/null && echo open" \
    | grep -q "open" \
    && ok "guacd → desktop-service:3389 reachable" \
    || fail "guacd → desktop-service:3389 not reachable"
else
  fail "No guacd pod found"
fi

# ── Database: all-users group and permissions ─────────────────────────────────

PGPOD=$(kubectl get pod -n db -l cnpg.io/instanceRole=primary \
  -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)

if [ -n "$PGPOD" ]; then
  GUAC_DB_PASS=$(kubectl get secret -n db postgres-app-secret \
    -o jsonpath='{.data.password}' | base64 -d)

  GROUP_COUNT=$(kubectl exec -n db "$PGPOD" -- \
    env PGPASSWORD="$GUAC_DB_PASS" \
    psql -h 127.0.0.1 -U postgres_user -d guacamole_db -tAc \
    "SELECT COUNT(*) FROM guacamole_entity WHERE name='all-users' AND type='USER_GROUP';" \
    2>/dev/null | tr -d ' \n' || echo 0)
  [ "${GROUP_COUNT:-0}" -ge 1 ] \
    && ok "all-users group exists in guacamole_db" \
    || fail "all-users group missing from guacamole_db"

  PERM_COUNT=$(kubectl exec -n db "$PGPOD" -- \
    env PGPASSWORD="$GUAC_DB_PASS" \
    psql -h 127.0.0.1 -U postgres_user -d guacamole_db -tAc \
    "SELECT COUNT(*) FROM guacamole_connection_permission gcp
     JOIN guacamole_entity ge ON gcp.entity_id = ge.entity_id
     WHERE ge.name = 'all-users' AND gcp.permission = 'READ';" \
    2>/dev/null | tr -d ' \n' || echo 0)
  [ "${PERM_COUNT:-0}" -ge 1 ] \
    && ok "all-users group has READ permission on connection" \
    || fail "all-users group has no connection permissions"

else
  fail "No PostgreSQL primary pod found — skipping DB tests"
fi

# ── Self-healing: pod recreation ──────────────────────────────────────────────

OIDC_GROUPS_CLAIM=$(kubectl get deployment guacamole-deployment -n backend \
  -o jsonpath='{.spec.template.spec.containers[?(@.name=="guacamole")].env[?(@.name=="OPENID_GROUPS_CLAIM_TYPE")].value}' \
  2>/dev/null || true)
[ "$OIDC_GROUPS_CLAIM" = "groups" ] \
  && ok "Guacamole maps authorization from the OIDC groups claim" \
  || fail "OPENID_GROUPS_CLAIM_TYPE is not configured as groups"

echo "  Testing self-healing: deleting one Guacamole pod..."
DEL_POD=$(kubectl get pod -n backend -l app=guacamole \
  -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)

if [ -n "$DEL_POD" ]; then
  kubectl delete pod -n backend "$DEL_POD" --grace-period=0 &>/dev/null
  sleep 15
  RUNNING_AFTER=$(kubectl get pods -n backend -l app=guacamole --no-headers \
    | grep -c "Running" || true)
  [ "$RUNNING_AFTER" -ge 2 ] \
    && ok "Self-healing: $RUNNING_AFTER Guacamole pods running after pod deletion" \
    || fail "Self-healing: only $RUNNING_AFTER pods running after deletion (expected >=2)"
else
  fail "Self-healing: no Guacamole pod found to delete"
fi

# ── Summary ───────────────────────────────────────────────────────────────────

echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
