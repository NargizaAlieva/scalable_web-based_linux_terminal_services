#!/usr/bin/env bash
set -euo pipefail

# Copies the CloudNativePG server CA certificate from the db namespace into
# the auth namespace so Keycloak can verify the PostgreSQL server certificate
# (KC_DB_URL_PROPERTIES uses sslmode=verify-full with this CA).
#
# The source secret is created by the CloudNativePG operator shortly after
# the Cluster resource is applied, so this script waits for it briefly.
# Keycloak pods stay in ContainerCreating until the target secret exists.

SOURCE_NAMESPACE="${POSTGRES_NAMESPACE:-db}"
SOURCE_SECRET="${POSTGRES_CA_SECRET:-postgres-cluster-ca}"
TARGET_NAMESPACE="${KEYCLOAK_NAMESPACE:-auth}"
TARGET_SECRET="${TARGET_CA_SECRET:-postgres-ca}"
TIMEOUT_SECONDS="${POSTGRES_CA_TIMEOUT:-120}"

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    printf '[sync-postgres-ca] missing required command: %s\n' "$1" >&2
    exit 1
  fi
}

require_command kubectl
require_command base64

kubectl get namespace "$SOURCE_NAMESPACE" >/dev/null
kubectl get namespace "$TARGET_NAMESPACE" >/dev/null

elapsed=0
until kubectl get secret "$SOURCE_SECRET" -n "$SOURCE_NAMESPACE" >/dev/null 2>&1; do
  if [ "$elapsed" -ge "$TIMEOUT_SECONDS" ]; then
    printf '[sync-postgres-ca] timed out waiting for secret %s/%s\n' \
      "$SOURCE_NAMESPACE" "$SOURCE_SECRET" >&2
    printf '[sync-postgres-ca] apply k8s/db/postgres/cnpg-cluster.yaml first\n' >&2
    exit 1
  fi
  printf '[sync-postgres-ca] waiting for the CloudNativePG operator to create %s/%s...\n' \
    "$SOURCE_NAMESPACE" "$SOURCE_SECRET"
  sleep 5
  elapsed=$((elapsed + 5))
done

WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT

kubectl get secret "$SOURCE_SECRET" -n "$SOURCE_NAMESPACE" \
  -o 'jsonpath={.data.ca\.crt}' | base64 -d > "$WORKDIR/ca.crt"

if [ ! -s "$WORKDIR/ca.crt" ]; then
  printf '[sync-postgres-ca] secret %s/%s has no ca.crt key\n' \
    "$SOURCE_NAMESPACE" "$SOURCE_SECRET" >&2
  exit 1
fi

kubectl create secret generic "$TARGET_SECRET" \
  --from-file=ca.crt="$WORKDIR/ca.crt" \
  -n "$TARGET_NAMESPACE" \
  --dry-run=client -o yaml | kubectl apply -f -

printf '[sync-postgres-ca] synced PostgreSQL CA into secret %s/%s\n' \
  "$TARGET_NAMESPACE" "$TARGET_SECRET"
