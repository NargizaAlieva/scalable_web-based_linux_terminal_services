#!/usr/bin/env bash
set -euo pipefail

# Generates a self-signed TLS certificate for keycloak.local and stores it in
# the keycloak-tls-secret Secret used by k8s/auth/keycloak/keycloak-ingress.yaml.
#
# This is a local/kind development certificate, not suitable for production.
# It exists so the Keycloak ingress can serve HTTPS instead of plaintext HTTP,

NAMESPACE="${KEYCLOAK_NAMESPACE:-auth}"
SECRET_NAME="${KEYCLOAK_TLS_SECRET:-keycloak-tls-secret}"
HOST="${KEYCLOAK_TLS_HOST:-keycloak.local}"
DAYS="${KEYCLOAK_TLS_DAYS:-825}"
KEY_BITS="${KEYCLOAK_TLS_KEY_BITS:-4096}"

require_command() {
  if ! command -v "$1" >/dev/null 2>&1; then
    printf '[generate-keycloak-tls] missing required command: %s\n' "$1" >&2
    exit 1
  fi
}

require_command kubectl
require_command openssl

case "$DAYS" in
  ''|*[!0-9]*)
    printf '[generate-keycloak-tls] KEYCLOAK_TLS_DAYS must be a positive integer\n' >&2
    exit 1
    ;;
esac

case "$KEY_BITS" in
  ''|*[!0-9]*)
    printf '[generate-keycloak-tls] KEYCLOAK_TLS_KEY_BITS must be a positive integer\n' >&2
    exit 1
    ;;
esac

if [ "$KEY_BITS" -lt 3072 ]; then
  printf '[generate-keycloak-tls] KEYCLOAK_TLS_KEY_BITS must be at least 3072\n' >&2
  exit 1
fi

if [ -z "$HOST" ]; then
  printf '[generate-keycloak-tls] KEYCLOAK_TLS_HOST must not be empty\n' >&2
  exit 1
fi

case "$HOST" in
  *[!A-Za-z0-9.-]*|.*|*.)
    printf '[generate-keycloak-tls] KEYCLOAK_TLS_HOST must be a DNS name using only letters, numbers, dots and hyphens\n' >&2
    exit 1
    ;;
esac

kubectl get namespace "$NAMESPACE" >/dev/null

if kubectl get secret "$SECRET_NAME" -n "$NAMESPACE" >/dev/null 2>&1; then
  printf '[generate-keycloak-tls] %s already exists in namespace %s, leaving it in place\n' \
    "$SECRET_NAME" "$NAMESPACE"
  printf '[generate-keycloak-tls] delete the secret first if you need to rotate the certificate\n'
  exit 0
fi

WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT
umask 077

cat >"$WORKDIR/openssl.cnf" <<EOF
[req]
distinguished_name = req_distinguished_name
x509_extensions = v3_req
prompt = no

[req_distinguished_name]
CN = ${HOST}
O = group7

[v3_req]
basicConstraints = critical,CA:FALSE
keyUsage = critical,digitalSignature,keyEncipherment
extendedKeyUsage = serverAuth
subjectAltName = @alt_names

[alt_names]
DNS.1 = ${HOST}
EOF

openssl req -x509 -nodes \
  -sha256 \
  -config "$WORKDIR/openssl.cnf" \
  -newkey "rsa:${KEY_BITS}" \
  -keyout "$WORKDIR/tls.key" \
  -out "$WORKDIR/tls.crt" \
  -days "$DAYS" \
  >/dev/null 2>&1

kubectl create secret tls "$SECRET_NAME" \
  --cert="$WORKDIR/tls.crt" \
  --key="$WORKDIR/tls.key" \
  -n "$NAMESPACE" \
  --dry-run=client -o yaml | kubectl apply -f -

printf '[generate-keycloak-tls] created self-signed %s-bit SHA-256 certificate for %s in secret %s/%s\n' \
  "$KEY_BITS" "$HOST" "$NAMESPACE" "$SECRET_NAME"
printf '[generate-keycloak-tls] browsers will show a certificate warning for this self-signed cert; that is expected in kind/local development\n'
