#!/usr/bin/env bash
set -euo pipefail

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    printf '[configure-secrets] missing required command: %s\n' "$1" >&2
    exit 1
  fi
}

require_command kubectl
require_command openssl
require_command base64

existing_or_generated() {
  namespace="$1"
  secret="$2"
  key="$3"
  override="$4"

  if [ -n "$override" ]; then
    printf '%s' "$override"
    return
  fi

  encoded="$(kubectl get secret "$secret" -n "$namespace" \
    -o "jsonpath={.data.$key}" 2>/dev/null || true)"
  if [ -n "$encoded" ]; then
    printf '%s' "$encoded" | base64 -d
    return
  fi

  openssl rand -base64 32 | tr -d '\r\n'
}

for namespace in auth backend db; do
  kubectl get namespace "$namespace" >/dev/null
done

POSTGRES_APP_PASSWORD_VALUE="$(existing_or_generated \
  db postgres-app-secret password "${POSTGRES_PASSWORD:-}")"
POSTGRES_SUPER_PASSWORD_VALUE="$(existing_or_generated \
  db postgres-superuser-secret password "${POSTGRES_SUPERUSER_PASSWORD:-}")"
KEYCLOAK_ADMIN_PASSWORD_VALUE="$(existing_or_generated \
  auth keycloak-secret KEYCLOAK_ADMIN_PASSWORD "${KEYCLOAK_ADMIN_PASSWORD:-}")"
OIDC_SECRET_VALUE="$(existing_or_generated \
  auth keycloak-secret GUACAMOLE_OIDC_CLIENT_SECRET "${GUACAMOLE_OIDC_CLIENT_SECRET:-}")"
MINIO_ACCESS_KEY_VALUE="$(existing_or_generated \
  db minio-secret ACCESS_KEY "${MINIO_ACCESS_KEY:-}")"
MINIO_SECRET_KEY_VALUE="$(existing_or_generated \
  db minio-secret SECRET_KEY "${MINIO_SECRET_KEY:-}")"
DESKTOP_PASSWORD_VALUE="$(existing_or_generated \
  backend desktop-secret DESKTOP_PASSWORD "${DESKTOP_PASSWORD:-}")"

kubectl create secret generic postgres-app-secret -n db \
  --type=kubernetes.io/basic-auth \
  --from-literal=username=postgres_user \
  --from-literal=password="$POSTGRES_APP_PASSWORD_VALUE" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl create secret generic postgres-superuser-secret -n db \
  --type=kubernetes.io/basic-auth \
  --from-literal=username=postgres \
  --from-literal=password="$POSTGRES_SUPER_PASSWORD_VALUE" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl create secret generic minio-secret -n db \
  --from-literal=ACCESS_KEY="$MINIO_ACCESS_KEY_VALUE" \
  --from-literal=SECRET_KEY="$MINIO_SECRET_KEY_VALUE" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl create secret generic keycloak-secret -n auth \
  --from-literal=KEYCLOAK_ADMIN="${KEYCLOAK_ADMIN:-admin}" \
  --from-literal=KEYCLOAK_ADMIN_PASSWORD="$KEYCLOAK_ADMIN_PASSWORD_VALUE" \
  --from-literal=KC_DB_USERNAME=postgres_user \
  --from-literal=KC_DB_PASSWORD="$POSTGRES_APP_PASSWORD_VALUE" \
  --from-literal=GUACAMOLE_OIDC_CLIENT_SECRET="$OIDC_SECRET_VALUE" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl create secret generic guacamole-db-secret -n backend \
  --from-literal=POSTGRESQL_USER=postgres_user \
  --from-literal=POSTGRESQL_PASSWORD="$POSTGRES_APP_PASSWORD_VALUE" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl create secret generic guacamole-oidc-secret -n backend \
  --from-literal=OPENID_CLIENT_SECRET="$OIDC_SECRET_VALUE" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl create secret generic desktop-secret -n backend \
  --from-literal=DESKTOP_PASSWORD="$DESKTOP_PASSWORD_VALUE" \
  --dry-run=client -o yaml | kubectl apply -f -

printf '[configure-secrets] synchronized project secrets without printing values\n'
