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
    --data-urlencode "username=${KC_ADMIN}" \
    --data-urlencode "password=${KC_ADMIN_PASSWORD}" \
    -d "grant_type=password" | jq -r '.access_token')

  if [ -z "$TOKEN" ] || [ "$TOKEN" = "null" ]; then
    echo "[sync] ERROR: Failed to get token, retrying in 30s..."
    sleep 30
    continue
  fi

  # Fetch every Keycloak user. The Admin API is paginated and silently
  # truncates results if only one max=1000 request is used.
  KEYCLOAK_USERS=""
  FIRST=0
  PAGE_SIZE=100
  FETCH_FAILED=0

  while true; do
    KEYCLOAK_USERS_JSON=$(curl -sf --max-time 10 \
      "${KEYCLOAK_BASE_URL}/admin/realms/${REALM}/users?first=${FIRST}&max=${PAGE_SIZE}" \
      -H "Authorization: Bearer ${TOKEN}") || FETCH_FAILED=1

    if [ "$FETCH_FAILED" = "1" ]; then
      echo "[sync] ERROR: Failed to fetch a Keycloak user page."
      break
    fi

    if ! echo "$KEYCLOAK_USERS_JSON" | jq -e 'type == "array"' >/dev/null; then
      echo "[sync] ERROR: Failed to fetch a valid Keycloak user page."
      FETCH_FAILED=1
      break
    fi

    PAGE_USERS=$(echo "$KEYCLOAK_USERS_JSON" | jq -r '.[].username')
    if [ -n "$PAGE_USERS" ]; then
      KEYCLOAK_USERS="${KEYCLOAK_USERS}${KEYCLOAK_USERS:+
}${PAGE_USERS}"
    fi

    PAGE_COUNT=$(echo "$KEYCLOAK_USERS_JSON" | jq 'length')
    if [ "$PAGE_COUNT" -lt "$PAGE_SIZE" ]; then
      break
    fi

    FIRST=$((FIRST + PAGE_SIZE))
  done

  if [ "$FETCH_FAILED" = "1" ]; then
    echo "[sync] ERROR: User synchronization aborted, retrying in 30s..."
    sleep 30
    continue
  fi

  # Finding all running desktop pods to sync accounts into
  # --request-timeout is intentionally omitted: combined with in-cluster
  # config it makes this kubectl version (client-go) drop the API server
  # address and fall back to localhost:8080.
  DESKTOP_PODS=$(kubectl get pods -n "${DESKTOP_NAMESPACE}" \
    -l "${DESKTOP_LABEL}" \
    --field-selector=status.phase=Running \
    --no-headers \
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

    # Stable UIDs keep shared NFS ownership consistent across desktop pods.
    USER_CHECKSUM=$(printf '%s' "$USERNAME" | cksum | awk '{print $1}')
    USER_UID=$((20000 + USER_CHECKSUM % 40000))

    for POD in $DESKTOP_PODS; do
      echo "[sync] Ensuring Linux user '$USERNAME' exists in pod '$POD'..."

      kubectl exec -n "${DESKTOP_NAMESPACE}" "$POD" -- bash -c "
        UID_OWNER=\$(getent passwd '$USER_UID' | cut -d: -f1 || true)
        if [ -n \"\$UID_OWNER\" ] && [ \"\$UID_OWNER\" != '$USERNAME' ]; then
          echo '[sync] ERROR: UID $USER_UID is already assigned to another account.'
          exit 1
        fi

        if ! id '$USERNAME' &>/dev/null; then
          if [ ! -d '/home/$USERNAME' ]; then
            # First pod: create the user and home directory normally.
            useradd -m -u '$USER_UID' -s /bin/bash '$USERNAME'
          else
            # Subsequent pods register the same UID without recreating the
            # shared home directory.
            useradd -M -u '$USER_UID' -d '/home/$USERNAME' -s /bin/bash '$USERNAME'
          fi
          echo '[sync] Created Linux user $USERNAME'
        elif [ \"\$(id -u '$USERNAME')\" != '$USER_UID' ]; then
          usermod -u '$USER_UID' '$USERNAME'
          chown -R '$USERNAME:$USERNAME' '/home/$USERNAME'
          echo '[sync] Migrated Linux UID for $USERNAME to $USER_UID'
        fi

        # Demo credential contract shared with sql/guacamole-setup.sql.
        # A production deployment should replace this with PAM/OIDC.
        echo '$USERNAME:$USERNAME' | chpasswd
      " || echo "[sync] WARNING: Failed to create user '$USERNAME' in pod '$POD'"
    done
  done

  # Removing Linux accounts that no longer exist in Keycloak
  echo "[sync] Checking for stale Linux users..."

  for POD in $DESKTOP_PODS; do
    LOCAL_USERS=$(kubectl exec -n "${DESKTOP_NAMESPACE}" "$POD" -- \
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
        kubectl exec -n "${DESKTOP_NAMESPACE}" "$POD" -- userdel "$LOCAL_USER" \
          || echo "[sync] WARNING: Failed to remove user '$LOCAL_USER' from pod '$POD'"
      fi
    done
  done

  touch /tmp/last-successful-sync
  echo "[sync] Cycle done, sleeping 30s..."
  sleep 30
done
