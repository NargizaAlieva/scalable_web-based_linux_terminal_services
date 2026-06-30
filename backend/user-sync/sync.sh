#!/bin/bash

KEYCLOAK_BASE_URL="${KEYCLOAK_BASE_URL:-http://keycloak-service.auth.svc.cluster.local:8080/auth}"
REALM="${KEYCLOAK_REALM:-group7}"
DESKTOP_NAMESPACE="${DESKTOP_NAMESPACE:-backend}"
DESKTOP_LABEL="${DESKTOP_LABEL:-app=desktop}"

echo "[sync] Starting Linux user sync loop..."

while true; do
  # Getting a short-lived admin token from the Keycloak master realm
  echo "[sync] Fetching Keycloak token..."

  TOKEN=$(curl -sf --max-time 10 -X POST \
    "${KEYCLOAK_BASE_URL}/realms/master/protocol/openid-connect/token" \
    -d "client_id=admin-cli" \
    -d "username=${KC_ADMIN}" \
    -d "password=${KC_ADMIN_PASSWORD}" \
    -d "grant_type=password" | jq -r '.access_token')

  if [ -z "$TOKEN" ] || [ "$TOKEN" = "null" ]; then
    echo "[sync] ERROR: Failed to get token, retrying in 30s..."
    sleep 30
    continue
  fi

  # Fetching all users from the project realm
  KEYCLOAK_USERS_JSON=$(curl -sf --max-time 10 \
    "${KEYCLOAK_BASE_URL}/admin/realms/${REALM}/users?max=1000" \
    -H "Authorization: Bearer ${TOKEN}")

  if [ -z "$KEYCLOAK_USERS_JSON" ]; then
    echo "[sync] ERROR: Failed to fetch users from Keycloak, retrying in 30s..."
    sleep 30
    continue
  fi

  if ! echo "$KEYCLOAK_USERS_JSON" | jq -e 'type == "array"' >/dev/null; then
    echo "[sync] ERROR: Unexpected Keycloak users response, retrying in 30s..."
    sleep 30
    continue
  fi

  KEYCLOAK_USERS=$(echo "$KEYCLOAK_USERS_JSON" | jq -r '.[].username')

  # Finding all running desktop pods to sync accounts into
  DESKTOP_PODS=$(kubectl get pods -n "${DESKTOP_NAMESPACE}" \
    -l "${DESKTOP_LABEL}" \
    --field-selector=status.phase=Running \
    --no-headers \
    --request-timeout=15s \
    -o custom-columns=':metadata.name')

  if [ -z "$DESKTOP_PODS" ]; then
    echo "[sync] WARNING: No running desktop pods found."
    sleep 30
    continue
  fi

  # Ensure every Keycloak user has a Linux account in each desktop pod
  for USERNAME in $KEYCLOAK_USERS; do
    case "$USERNAME" in
      ""|[!a-zA-Z_]*|*[!a-zA-Z0-9_-]*)
        echo "[sync] Skipping invalid Linux username: $USERNAME"
        continue
        ;;
    esac

    for POD in $DESKTOP_PODS; do
      echo "[sync] Ensuring Linux user '$USERNAME' exists in pod '$POD'..."

      kubectl exec -n "${DESKTOP_NAMESPACE}" "$POD" --request-timeout=15s -- bash -c "
        if ! id '$USERNAME' &>/dev/null; then
          if [ ! -d '/home/$USERNAME' ]; then
            # First pod: create the user and home directory normally.
            useradd -m -s /bin/bash '$USERNAME'
          else
            # Subsequent pods: home already exists on shared NFS — register user without recreating it.
            useradd -M -d '/home/$USERNAME' -s /bin/bash '$USERNAME'
          fi
          # Password is random and not stored; Guacamole connects via shared desktop service account, not per-user passwords.
          PASSWORD=\"\$(tr -dc A-Za-z0-9 </dev/urandom | head -c 24)\"
          echo '$USERNAME:'"\$PASSWORD" | chpasswd
          echo '[sync] Created Linux user $USERNAME'
        fi
      " || echo "[sync] WARNING: Failed to create user '$USERNAME' in pod '$POD'"
    done
  done

  # Removing Linux accounts that no longer exist in Keycloak
  echo "[sync] Checking for stale Linux users..."

  for POD in $DESKTOP_PODS; do
    LOCAL_USERS=$(kubectl exec -n "${DESKTOP_NAMESPACE}" "$POD" --request-timeout=15s -- \
      awk -F: '$3 >= 1000 && $1 != "desktopuser" && $1 != "nobody" {print $1}' \
      /etc/passwd 2>/dev/null || true)

    for LOCAL_USER in $LOCAL_USERS; do
      FOUND=0
      for KC_USER in $KEYCLOAK_USERS; do
        if [ "$LOCAL_USER" = "$KC_USER" ]; then
          FOUND=1
          break
        fi
      done

      if [ "$FOUND" = "0" ]; then
        echo "[sync] Removing stale Linux user '$LOCAL_USER' from pod '$POD'..."
        kubectl exec -n "${DESKTOP_NAMESPACE}" "$POD" --request-timeout=15s -- userdel "$LOCAL_USER" \
          || echo "[sync] WARNING: Failed to remove user '$LOCAL_USER' from pod '$POD'"
      fi
    done
  done

  echo "[sync] Cycle done, sleeping 30s..."
  sleep 30
done
