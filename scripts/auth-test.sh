#!/bin/bash
set -e
PASS=0; FAIL=0

ok()   { echo "  [PASS] $1"; PASS=$((PASS+1)); }
fail() { echo "  [FAIL] $1"; FAIL=$((FAIL+1)); }

echo "=== Auth Tests (Keycloak + user-sync) ==="

# Keycloak pods running
KC_PODS=$(kubectl get pods -n auth -l app=keycloak --no-headers | grep -c "Running" || true)
[ "$KC_PODS" -ge 2 ] \
  && ok "Keycloak pods running: $KC_PODS (HA)" \
  || fail "Expected >=2 Keycloak pods, got $KC_PODS"

# Keycloak health
KC_POD=$(kubectl get pod -n auth -l app=keycloak -o jsonpath='{.items[0].metadata.name}')
STATUS=$(kubectl exec -n auth "$KC_POD" -- \
  curl -s -o /dev/null -w "%{http_code}" http://localhost:8080/auth/health/ready || echo 000)
[ "$STATUS" = "200" ] \
  && ok "Keycloak health → $STATUS" \
  || fail "Keycloak health → $STATUS"

# Keycloak HPA
kubectl get hpa keycloak-hpa -n auth &>/dev/null \
  && ok "Keycloak HPA exists" \
  || fail "Keycloak HPA missing"

# OIDC config endpoint (guacamole realm)
STATUS=$(kubectl exec -n auth "$KC_POD" -- \
  curl -s -o /dev/null -w "%{http_code}" \
  http://localhost:8080/auth/realms/guacamole/.well-known/openid-configuration || echo 000)
[ "$STATUS" = "200" ] \
  && ok "Keycloak OIDC config (guacamole realm) → $STATUS" \
  || fail "Keycloak OIDC config → $STATUS"

# Keycloak HA: delete one pod, verify service stays up
KC_POD0=$(kubectl get pod -n auth -l app=keycloak -o jsonpath='{.items[0].metadata.name}')
kubectl delete pod -n auth "$KC_POD0" --grace-period=0 &>/dev/null
sleep 8
KC_POD1=$(kubectl get pod -n auth -l app=keycloak --field-selector=status.phase=Running \
  -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)
if [ -n "$KC_POD1" ]; then
  STATUS=$(kubectl exec -n auth "$KC_POD1" -- \
    curl -s -o /dev/null -w "%{http_code}" http://localhost:8080/auth/health/ready || echo 000)
  [ "$STATUS" = "200" ] \
    && ok "Keycloak HA: service available after pod restart" \
    || fail "Keycloak HA: service unavailable after pod restart ($STATUS)"
else
  fail "Keycloak HA: no running pod found after restart"
fi

# user-sync running
USERSYNC=$(kubectl get pods -n auth -l app=user-sync --no-headers | grep -c "Running" || true)
[ "$USERSYNC" -ge 1 ] \
  && ok "user-sync pod running" \
  || fail "user-sync pod not running"

# user-sync not crash-looping
RESTARTS=$(kubectl get pod -n auth -l app=user-sync \
  -o jsonpath='{.items[0].status.containerStatuses[0].restartCount}' 2>/dev/null || echo 99)
[ "$RESTARTS" -lt 5 ] \
  && ok "user-sync restart count: $RESTARTS" \
  || fail "user-sync restart count too high: $RESTARTS (crash loop?)"

# user-sync can reach Keycloak
USERSYNC_POD=$(kubectl get pod -n auth -l app=user-sync -o jsonpath='{.items[0].metadata.name}')
kubectl exec -n auth "$USERSYNC_POD" -- \
  sh -c "nc -z keycloak-service.auth.svc.cluster.local 8080 2>/dev/null && echo open" \
  | grep -q "open" \
  && ok "user-sync → Keycloak:8080 reachable" \
  || fail "user-sync → Keycloak:8080 not reachable"

# user-sync can reach PostgreSQL
kubectl exec -n auth "$USERSYNC_POD" -- \
  sh -c "nc -z postgres-rw.db.svc.cluster.local 5432 2>/dev/null && echo open" \
  | grep -q "open" \
  && ok "user-sync → PostgreSQL:5432 reachable" \
  || fail "user-sync → PostgreSQL:5432 not reachable"

echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
