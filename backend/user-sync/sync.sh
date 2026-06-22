#!/bin/sh

echo "[sync] Starting user sync loop..."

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

  USERS=$(curl -sf \
    "http://keycloak-service.auth.svc.cluster.local:8080/auth/admin/realms/group7/users?max=1000" \
    -H "Authorization: Bearer ${TOKEN}" | jq -r '.[].username')

  if [ -z "$USERS" ]; then
    echo "[sync] No users found, retrying in 30s..."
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

  for USERNAME in $USERS; do
    case "$USERNAME" in
      *[!a-zA-Z0-9._-]*)
        echo "[sync] Skipping invalid username: $USERNAME"
        continue
        ;;
    esac

    echo "[sync] Processing user: $USERNAME"

    if ! PGPASSWORD="${PG_PASSWORD}" psql \
      -h postgres-cluster-rw.db.svc.cluster.local \
      -U postgres_user \
      -d guacamole_db \
      -c "INSERT INTO guacamole_entity (name, type)
          VALUES ('${USERNAME}', 'USER')
          ON CONFLICT (name, type) DO NOTHING;" \
      -q; then
      echo "[sync] ERROR: Failed to sync Guacamole user: $USERNAME"
      continue
    fi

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

    echo "[sync] Processed: $USERNAME"
  done

  echo "[sync] Cycle done, sleeping 30s..."
  sleep 30
done