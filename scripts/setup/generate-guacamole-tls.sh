#!/usr/bin/env bash
set -euo pipefail

# Generates a self-signed TLS certificate for hello.local and syncs it into
# the guacamole-tls-secret Secret used by k8s/ingress/guacamole-ingress.yaml.
#
# This is a local/kind development certificate, not suitable for production.
# It exists so the Guacamole ingress can serve HTTPS instead of plaintext
# HTTP, which matters because the OIDC session cookie (GUACAMOLE_ROUTE) and
# the Keycloak-issued tokens currently travel unencrypted over the network.

NAMESPACE="${GUACAMOLE_NAMESPACE:-backend}"
SECRET_NAME="${GUACAMOLE_TLS_SECRET:-guacamole-tls-secret}"
HOST="${GUACAMOLE_TLS_HOST:-hello.local}"
DAYS="${GUACAMOLE_TLS_DAYS:-825}"

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    printf '[generate-guacamole-tls] missing required command: %s\n' "$1" >&2
    exit 1
  fi
}

require_command kubectl
require_command openssl

kubectl get namespace "$NAMESPACE" >/dev/null

if kubectl get secret "$SECRET_NAME" -n "$NAMESPACE" >/dev/null 2>&1; then
  printf '[generate-guacamole-tls] %s already exists in namespace %s, leaving it in place\n' \
    "$SECRET_NAME" "$NAMESPACE"
  printf '[generate-guacamole-tls] delete the secret first if you need to rotate the certificate\n'
  exit 0
fi

WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT

openssl req -x509 -nodes -newkey rsa:2048 \
  -keyout "$WORKDIR/tls.key" \
  -out "$WORKDIR/tls.crt" \
  -days "$DAYS" \
  -subj "/CN=${HOST}/O=group7" \
  -addext "subjectAltName=DNS:${HOST}" \
  >/dev/null 2>&1

kubectl create secret tls "$SECRET_NAME" \
  --cert="$WORKDIR/tls.crt" \
  --key="$WORKDIR/tls.key" \
  -n "$NAMESPACE" \
  --dry-run=client -o yaml | kubectl apply -f -

printf '[generate-guacamole-tls] created self-signed certificate for %s in secret %s/%s\n' \
  "$HOST" "$NAMESPACE" "$SECRET_NAME"
printf '[generate-guacamole-tls] browsers will show a certificate warning for this self-signed cert; that is expected in kind/local development\n'
