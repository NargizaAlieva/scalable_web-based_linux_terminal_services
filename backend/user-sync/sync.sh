#!/bin/sh

echo "[sync] Starting Linux user sync loop..."

while true; do
  echo "[sync] Fetching Keycloak token..."

  TOKEN=$(curl -sf -X POST \
    "http://keycloak-service.auth.svc.cluster.local:8080/auth/realms/master/protocol/openid-connect/token" \
    -d "client_id=admin-cli" \
    -d "username=${KC_ADMIN}" \
    -d "password=${KC_ADMIN_PASSWORD}" \
    -d "grant_type=password" | jq -r '.access_token')

  if [ -z "$TOKEN" ] || [ "$TOKEN" = "null" ]; then
    echo "[sync] ERROR: Failed to get token, retrying in 30s..."
    sleep 30
    continue
  fi

  KEYCLOAK_USERS=$(curl -sf \
    "http://keycloak-service.auth.svc.cluster.local:8080/auth/admin/realms/group7/users?max=1000" \
    -H "Authorization: Bearer ${TOKEN}" | jq -r '.[].username')

  if [ -z "$KEYCLOAK_USERS" ]; then
    echo "[sync] No users found in Keycloak, retrying in 30s..."
    sleep 30
    continue
  fi

  DESKTOP_PODS=$(kubectl get pods -n backend \
    -l app=desktop \
    --field-selector=status.phase=Running \
    --no-headers \
    -o custom-columns=':metadata.name')

  if [ -z "$DESKTOP_PODS" ]; then
    echo "[sync] WARNING: No running desktop pods found."
    sleep 30
    continue
  fi

  # Guacamole authorization comes directly from the Keycloak "groups" claim.
  # This service only manages Linux accounts in the desktop pods.
  for USERNAME in $KEYCLOAK_USERS; do
    case "$USERNAME" in
      ""|[!a-zA-Z_]*|*[!a-zA-Z0-9_-]*)
        echo "[sync] Skipping invalid Linux username: $USERNAME"
        continue
        ;;
    esac

    for POD in $DESKTOP_PODS; do
      echo "[sync] Ensuring Linux user '$USERNAME' exists in pod '$POD'..."

      kubectl exec -n backend "$POD" -- bash -c "
        if ! id '$USERNAME' &>/dev/null; then
          useradd -m -s /bin/bash '$USERNAME'
          echo '$USERNAME:$USERNAME' | chpasswd
          echo '[sync] Created Linux user $USERNAME'
        fi
      " || echo "[sync] WARNING: Failed to create user '$USERNAME' in pod '$POD'"
    done
  done

  # Remove stale accounts without deleting the shared NFS home directory.
  # Guacamole access itself is revoked immediately through the OIDC role.
  echo "[sync] Checking for stale Linux users..."

  for POD in $DESKTOP_PODS; do
    LOCAL_USERS=$(kubectl exec -n backend "$POD" -- \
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
        kubectl exec -n backend "$POD" -- userdel "$LOCAL_USER" \
          || echo "[sync] WARNING: Failed to remove user '$LOCAL_USER' from pod '$POD'"
      fi
    done
  done

  echo "[sync] Cycle done, sleeping 30s..."
  sleep 30
done
