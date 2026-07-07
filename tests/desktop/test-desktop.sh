#!/usr/bin/env bash
set -uo pipefail
PASS=0; FAIL=0

ok()   { echo "  [PASS] $1"; PASS=$((PASS+1)); }
fail() { echo "  [FAIL] $1"; FAIL=$((FAIL+1)); }

NS=backend
APP=desktop

echo "=== Desktop Backend Layer Tests ==="

kubectl get namespace "$NS" &>/dev/null \
  && ok "namespace '$NS' exists" \
  || fail "namespace '$NS' not found"

kubectl get deployment desktop-deployment -n "$NS" &>/dev/null \
  && ok "desktop-deployment exists" \
  || fail "desktop-deployment not found"

DESKTOP_PODS=$(kubectl get pods -n "$NS" -l app="$APP" --no-headers 2>/dev/null \
  | grep -c "Running" || true)
[ "$DESKTOP_PODS" -ge 1 ] \
  && ok "desktop pods running: $DESKTOP_PODS" \
  || fail "expected >=1 running desktop pod, got $DESKTOP_PODS"

DESKTOP_POD=$(kubectl get pod -n "$NS" -l app="$APP" \
  -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)

if [ -n "$DESKTOP_POD" ]; then
  READY=$(kubectl get pod "$DESKTOP_POD" -n "$NS" \
    -o jsonpath='{.status.containerStatuses[0].ready}' 2>/dev/null || echo "false")
  [ "$READY" = "true" ] \
    && ok "desktop pod $DESKTOP_POD is ready" \
    || fail "desktop pod $DESKTOP_POD not ready"
else
  fail "no desktop pod found"
fi

kubectl get service desktop-service -n "$NS" &>/dev/null \
  && ok "desktop-service exists" \
  || fail "desktop-service not found"

EP_COUNT=$(kubectl get endpoints desktop-service -n "$NS" \
  -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null | wc -w | tr -d ' ')
[ "${EP_COUNT:-0}" -ge 1 ] \
  && ok "desktop-service has $EP_COUNT endpoint(s)" \
  || fail "desktop-service has no ready endpoints"

if [ -n "$DESKTOP_POD" ]; then
  PORT_OPEN=$(kubectl exec -n "$NS" "$DESKTOP_POD" -- \
    bash -c 'exec 3<>/dev/tcp/127.0.0.1/3389 && echo open' 2>/dev/null || echo closed)
  echo "$PORT_OPEN" | grep -q "open" \
    && ok "xrdp listening on 3389 inside pod" \
    || fail "xrdp port 3389 not reachable inside pod"
fi

if [ -n "$DESKTOP_POD" ]; then
  SVC_OPEN=$(kubectl exec -n "$NS" "$DESKTOP_POD" -- \
    bash -c 'exec 3<>/dev/tcp/desktop-service/3389 && echo open' 2>/dev/null || echo closed)
  echo "$SVC_OPEN" | grep -q "open" \
    && ok "desktop-service:3389 reachable via cluster DNS" \
    || fail "desktop-service:3389 not reachable via cluster DNS"
fi

PVC_PHASE=$(kubectl get pvc desktop-home-pvc -n "$NS" \
  -o jsonpath='{.status.phase}' 2>/dev/null || echo "")
[ "$PVC_PHASE" = "Bound" ] \
  && ok "PVC desktop-home-pvc is Bound" \
  || fail "PVC desktop-home-pvc not Bound (phase: '${PVC_PHASE:-missing}')"

if [ -n "$DESKTOP_POD" ]; then
  MOUNTED=$(kubectl exec -n "$NS" "$DESKTOP_POD" -- \
    sh -c "mount | grep -q ' /home ' && echo mounted" 2>/dev/null || echo no)
  echo "$MOUNTED" | grep -q "mounted" \
    && ok "PVC mounted at /home in pod" \
    || fail "/home is not a mounted volume in pod"

  WRITABLE=$(kubectl exec -n "$NS" "$DESKTOP_POD" -- \
    sh -c "touch /home/.write-test && rm -f /home/.write-test && echo ok" 2>/dev/null || echo no)
  echo "$WRITABLE" | grep -q "ok" \
    && ok "/home is writable" \
    || fail "/home is not writable"
fi

kubectl get hpa desktop-hpa -n "$NS" &>/dev/null \
  && ok "desktop-hpa exists" \
  || fail "desktop-hpa missing"

HPA_MIN=$(kubectl get hpa desktop-hpa -n "$NS" \
  -o jsonpath='{.spec.minReplicas}' 2>/dev/null || echo 0)
[ "${HPA_MIN:-0}" -ge 3 ] \
  && ok "desktop-hpa minReplicas: $HPA_MIN" \
  || fail "desktop-hpa minReplicas too low: ${HPA_MIN:-0}"

PDB_MIN=$(kubectl get pdb desktop-pdb -n "$NS" \
  -o jsonpath='{.spec.minAvailable}' 2>/dev/null || echo "")
[ "${PDB_MIN:-0}" = "2" ] \
  && ok "desktop-pdb exists with minAvailable: $PDB_MIN" \
  || fail "desktop-pdb missing or minAvailable != 2 (got '${PDB_MIN:-missing}')"

kubectl get networkpolicy desktop-netpol -n "$NS" &>/dev/null \
  && ok "desktop-netpol NetworkPolicy exists" \
  || fail "desktop-netpol NetworkPolicy missing"

if [ -n "$DESKTOP_POD" ]; then
  MARKER="/home/.persist-test-$$"
  echo "  Testing persistence across pod restart (marker: $MARKER)..."

  kubectl exec -n "$NS" "$DESKTOP_POD" -- \
    sh -c "echo group7-persist > $MARKER" &>/dev/null \
    && ok "marker written to persistent volume" \
    || fail "could not write marker to /home"

  OLD_POD="$DESKTOP_POD"
  kubectl delete pod -n "$NS" "$OLD_POD" --grace-period=0 &>/dev/null
  kubectl wait --for=delete pod/"$OLD_POD" -n "$NS" --timeout=60s &>/dev/null || true
  kubectl rollout status deployment/desktop-deployment -n "$NS" \
    --timeout=120s &>/dev/null || true

  NEW_POD=$(kubectl get pod -n "$NS" -l app="$APP" \
    --field-selector=status.phase=Running \
    -o jsonpath="{.items[?(@.metadata.name!=\"$OLD_POD\")].metadata.name}" 2>/dev/null \
    | awk '{print $1}')

  if [ -n "$NEW_POD" ] && [ "$NEW_POD" != "$OLD_POD" ]; then
    PERSISTED=$(kubectl exec -n "$NS" "$NEW_POD" -- \
      sh -c "cat $MARKER 2>/dev/null" 2>/dev/null || echo "")
    [ "$PERSISTED" = "group7-persist" ] \
      && ok "marker survived pod restart (read from $NEW_POD)" \
      || fail "marker did NOT survive pod restart"

    kubectl exec -n "$NS" "$NEW_POD" -- sh -c "rm -f $MARKER" &>/dev/null || true
  else
    fail "no running desktop pod after restart"
  fi
fi

DESIRED=$(kubectl get deployment desktop-deployment -n "$NS" \
  -o jsonpath='{.spec.replicas}' 2>/dev/null || echo 0)
RUNNING_AFTER=$(kubectl get pods -n "$NS" -l app="$APP" --no-headers 2>/dev/null \
  | grep -c "Running" || true)
[ "$RUNNING_AFTER" -ge "${DESIRED:-1}" ] \
  && ok "self-healing: $RUNNING_AFTER/$DESIRED desktop pods running" \
  || fail "self-healing: only $RUNNING_AFTER/$DESIRED desktop pods running"

echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1