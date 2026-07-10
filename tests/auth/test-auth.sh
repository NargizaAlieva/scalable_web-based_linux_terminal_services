#!/bin/bash
PASS=0; FAIL=0

ok()   { echo "  [PASS] $1"; PASS=$((PASS+1)); }
fail() { echo "  [FAIL] $1"; FAIL=$((FAIL+1)); }

echo "=== Auth Tests (Keycloak + user-sync) ==="

# --- Keycloak HA objects: ready replicas, HPA, headless service, PDB, ingress ---

READY_KC_PODS=$(kubectl get pods -n auth -l app=keycloak \
  -o jsonpath='{range .items[*]}{.status.containerStatuses[0].ready}{"\n"}{end}' 2>/dev/null \
  | grep -c true || true)
[ "$READY_KC_PODS" -ge 2 ] \
  && ok "Keycloak ready pods: $READY_KC_PODS (HA)" \
  || fail "Expected >=2 ready Keycloak pods, got $READY_KC_PODS"

kubectl get hpa keycloak-hpa -n auth &>/dev/null \
  && ok "Keycloak HPA exists" \
  || fail "Keycloak HPA missing"

kubectl get svc keycloak-headless -n auth &>/dev/null \
  && ok "Keycloak headless service exists" \
  || fail "Keycloak headless service missing"

kubectl get pdb keycloak-pdb -n auth &>/dev/null \
  && ok "Keycloak PDB exists" \
  || fail "Keycloak PDB missing"

kubectl get ingress keycloak-ingress -n auth &>/dev/null \
  && ok "Keycloak Ingress exists" \
  || fail "Keycloak Ingress missing"

# --- user-sync health ---

USERSYNC=$(kubectl get pods -n auth -l app=user-sync --no-headers | grep -c "Running" || true)
[ "$USERSYNC" -ge 1 ] \
  && ok "user-sync pod running" \
  || fail "user-sync pod not running"

RESTARTS=$(kubectl get pod -n auth -l app=user-sync \
  -o jsonpath='{.items[0].status.containerStatuses[0].restartCount}' 2>/dev/null || echo 99)
[ "$RESTARTS" -lt 5 ] \
  && ok "user-sync restart count: $RESTARTS" \
  || fail "user-sync restart count too high: $RESTARTS (crash loop?)"

# --- OIDC discovery reachable from inside the cluster ---

USERSYNC_POD=$(kubectl get pod -n auth -l app=user-sync \
  -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)

if [ -z "$USERSYNC_POD" ]; then
  fail "user-sync pod not found; skipping Keycloak reachability tests"
else
  STATUS=$(kubectl exec -n auth "$USERSYNC_POD" -- \
    curl -s -o /dev/null -w "%{http_code}" --max-time 10 \
    http://keycloak-service.auth.svc.cluster.local:8080/auth/realms/group7/.well-known/openid-configuration \
    2>/dev/null || echo 000)
  [ "$STATUS" = "200" ] \
    && ok "Keycloak OIDC config reachable (group7 realm): $STATUS" \
    || fail "Keycloak OIDC config unreachable: $STATUS"
fi

# --- user-sync RBAC: list and exec into desktop pods ---

kubectl auth can-i list pods -n backend \
  --as=system:serviceaccount:auth:user-sync-sa >/dev/null 2>&1 \
  && ok "user-sync RBAC: can list backend pods" \
  || fail "user-sync RBAC: cannot list backend pods"

kubectl auth can-i create pods --subresource=exec -n backend \
  --as=system:serviceaccount:auth:user-sync-sa >/dev/null 2>&1 \
  && ok "user-sync RBAC: can exec into backend pods" \
  || fail "user-sync RBAC: cannot exec into backend pods"

# --- Failover: delete one Keycloak pod, expect recovery (skippable) ---

if [ "${SKIP_DESTRUCTIVE_TESTS:-false}" != "true" ]; then
  KC_POD0=$(kubectl get pod -n auth -l app=keycloak -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)
  if [ -z "$KC_POD0" ]; then
    fail "Keycloak HA: no Keycloak pod found to delete"
  else
    kubectl delete pod -n auth "$KC_POD0" --grace-period=0 --force >/dev/null 2>&1
    kubectl rollout status deployment/keycloak-deployment -n auth --timeout=180s >/dev/null 2>&1 \
      && ok "Keycloak HA: deployment recovered after pod deletion" \
      || fail "Keycloak HA: deployment did not recover after pod deletion"
  fi

  READY_AFTER_DELETE=$(kubectl get pods -n auth -l app=keycloak \
    -o jsonpath='{range .items[*]}{.status.containerStatuses[0].ready}{"\n"}{end}' 2>/dev/null \
    | grep -c true || true)
  [ "$READY_AFTER_DELETE" -ge 2 ] \
    && ok "Keycloak HA: ready pods restored after deletion: $READY_AFTER_DELETE" \
    || fail "Keycloak HA: expected >=2 ready pods after deletion, got $READY_AFTER_DELETE"
else
  echo "  [SKIP] Keycloak HA pod deletion test skipped (SKIP_DESTRUCTIVE_TESTS=true)"
fi

# --- Live realm uses the group-based access design ---
KC_POD=$(kubectl get pod -n auth -l app=keycloak -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)
if [ -n "$KC_POD" ]; then
  REALM_CHECK=$(kubectl exec -n auth "$KC_POD" -- bash -c '
    cd /opt/keycloak/bin &&
    ./kcadm.sh config credentials --server http://localhost:8080/auth \
      --realm master --user "$KEYCLOAK_ADMIN" --password "$KEYCLOAK_ADMIN_PASSWORD" >/dev/null 2>&1 &&
    DG=$(./kcadm.sh get realms/group7 --fields defaultGroups --format csv --noquotes 2>/dev/null) &&
    CID=$(./kcadm.sh get clients -r group7 -q clientId=guacamole --fields id --format csv --noquotes 2>/dev/null) &&
    MP=$(./kcadm.sh get "clients/$CID/protocol-mappers/models" -r group7 --fields protocolMapper --format csv --noquotes 2>/dev/null) &&
    echo "$DG|$MP"' 2>/dev/null)
  echo "$REALM_CHECK" | grep -q "all-users" && echo "$REALM_CHECK" | grep -q "oidc-group-membership-mapper" \
    && ok "Live realm: /all-users default group and group membership mapper present" \
    || fail "Live realm drifted from the committed files — re-import the realm (see README realm note)"
else
  fail "Live realm check skipped: no Keycloak pod"
fi

# --- user-sync outcome: seeded user has a Linux account in a desktop pod ---
DESKTOP_POD=$(kubectl get pod -n backend -l app=desktop -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)
if [ -n "$DESKTOP_POD" ]; then
  kubectl exec -n backend "$DESKTOP_POD" -- id testuser >/dev/null 2>&1 \
    && ok "user-sync outcome: testuser Linux account exists in desktop pod" \
    || fail "user-sync outcome: testuser missing in desktop pod (check user-sync logs)"
else
  fail "user-sync outcome check skipped: no desktop pod"
fi

echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
