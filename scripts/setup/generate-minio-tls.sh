#!/usr/bin/env bash
set -euo pipefail

# Generates a self-signed TLS certificate for the in-cluster MinIO service and
# stores it in the minio-tls Secret. MinIO serves HTTPS when the certificate
# is mounted at /root/.minio/certs, and CloudNativePG verifies it through the
# barmanObjectStore endpointCA reference in k8s/db/postgres/cnpg-cluster.yaml.
#
# This is a local/kind development certificate, not suitable for production.
# It exists so PostgreSQL WAL archives and base backups do not travel over
# plaintext HTTP inside the cluster.
#
# Required before deploying the db layer: minio-deployment.yaml mounts this
# Secret and will not start without it.

NAMESPACE="${MINIO_NAMESPACE:-db}"
SECRET_NAME="${MINIO_TLS_SECRET:-minio-tls}"
SERVICE="${MINIO_SERVICE:-minio-service}"
DAYS="${MINIO_TLS_DAYS:-825}"

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    printf '[generate-minio-tls] missing required command: %s\n' "$1" >&2
    exit 1
  fi
}

require_command kubectl
require_command openssl

kubectl get namespace "$NAMESPACE" >/dev/null

if kubectl get secret "$SECRET_NAME" -n "$NAMESPACE" >/dev/null 2>&1; then
  printf '[generate-minio-tls] %s already exists in namespace %s, leaving it in place\n' \
    "$SECRET_NAME" "$NAMESPACE"
  printf '[generate-minio-tls] delete the secret first if you need to rotate the certificate\n'
  exit 0
fi

FQDN="${SERVICE}.${NAMESPACE}.svc.cluster.local"

WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT

# MSYS_NO_PATHCONV stops Git Bash on Windows from rewriting the /CN=...
# subject into a filesystem path; it is ignored on Linux and macOS. File
# arguments stay relative so that disabling the conversion cannot break them.
(
  cd "$WORKDIR"
  MSYS_NO_PATHCONV=1 openssl req -x509 -nodes -newkey rsa:4096 -sha256 \
    -keyout private.key \
    -out public.crt \
    -days "$DAYS" \
    -subj "/CN=${FQDN}/O=group7" \
    -addext "subjectAltName=DNS:${SERVICE},DNS:${SERVICE}.${NAMESPACE},DNS:${SERVICE}.${NAMESPACE}.svc,DNS:${FQDN}" \
    -addext "extendedKeyUsage=serverAuth" \
    >/dev/null 2>&1
)

# The certificate is self-signed, so it acts as its own CA. ca.crt is consumed
# by CloudNativePG (endpointCA) and by the minio-init mc Job.
kubectl create secret generic "$SECRET_NAME" \
  --from-file=public.crt="$WORKDIR/public.crt" \
  --from-file=private.key="$WORKDIR/private.key" \
  --from-file=ca.crt="$WORKDIR/public.crt" \
  -n "$NAMESPACE" \
  --dry-run=client -o yaml | kubectl apply -f -

printf '[generate-minio-tls] created self-signed certificate for %s in secret %s/%s\n' \
  "$FQDN" "$NAMESPACE" "$SECRET_NAME"
