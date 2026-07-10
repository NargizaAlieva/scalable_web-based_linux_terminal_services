#!/usr/bin/env bash
set -euo pipefail

# Initializes the Guacamole database on the current CNPG primary: loads the
# upstream schema (sql/guacamole-initdb.sql) only when the database is empty,
# then reapplies the idempotent project setup (sql/guacamole-setup.sql).
#
# Safe to re-run; existing data is never dropped. Run after the PostgreSQL
# cluster is Ready and configure-secrets.sh has been executed.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
NAMESPACE="${DB_NAMESPACE:-db}"
CLUSTER="${POSTGRES_CLUSTER:-postgres-cluster}"
DATABASE="${GUACAMOLE_DATABASE:-guacamole_db}"
USERNAME="${GUACAMOLE_DATABASE_USER:-postgres_user}"

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    printf '[init-guacamole-db] missing required command: %s\n' "$1" >&2
    exit 1
  fi
}

require_command kubectl
require_command base64

printf '[init-guacamole-db] waiting for CNPG cluster readiness\n'
kubectl wait "cluster/$CLUSTER" \
  -n "$NAMESPACE" \
  --for=condition=Ready \
  --timeout=300s

PRIMARY="$(kubectl get "cluster/$CLUSTER" -n "$NAMESPACE" \
  -o jsonpath='{.status.currentPrimary}')"

if [ -z "$PRIMARY" ]; then
  printf '[init-guacamole-db] CNPG did not report a current primary\n' >&2
  exit 1
fi

PASSWORD="$(kubectl get secret postgres-app-secret -n "$NAMESPACE" \
  -o jsonpath='{.data.password}' | base64 -d)"

if [ -z "$PASSWORD" ]; then
  printf '[init-guacamole-db] postgres application password is empty\n' >&2
  exit 1
fi

SCHEMA_EXISTS="$(kubectl exec -n "$NAMESPACE" "$PRIMARY" -- \
  env PGPASSWORD="$PASSWORD" \
  psql -h 127.0.0.1 -U "$USERNAME" -d "$DATABASE" -tAc \
  "SELECT to_regclass('public.guacamole_entity') IS NOT NULL;" \
  | tr -d '[:space:]')"

if [ "$SCHEMA_EXISTS" != "t" ]; then
  printf '[init-guacamole-db] loading Guacamole schema into %s\n' "$DATABASE"
  kubectl exec -i -n "$NAMESPACE" "$PRIMARY" -- \
    env PGPASSWORD="$PASSWORD" \
    psql -v ON_ERROR_STOP=1 -h 127.0.0.1 -U "$USERNAME" -d "$DATABASE" \
    < "$ROOT_DIR/sql/guacamole-initdb.sql"
else
  printf '[init-guacamole-db] Guacamole schema already exists; skipping base schema\n'
fi

printf '[init-guacamole-db] applying idempotent project setup\n'
kubectl exec -i -n "$NAMESPACE" "$PRIMARY" -- \
  env PGPASSWORD="$PASSWORD" \
  psql -v ON_ERROR_STOP=1 -h 127.0.0.1 -U "$USERNAME" -d "$DATABASE" \
  < "$ROOT_DIR/sql/guacamole-setup.sql"

printf '[init-guacamole-db] database initialization complete\n'
