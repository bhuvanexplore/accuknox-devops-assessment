#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

umask 077
mkdir -p certs

if [[ ! -f certs/ca.key || ! -f certs/ca.crt ]]; then
    openssl req -x509 -newkey rsa:3072 -nodes \
        -keyout certs/ca.key \
        -out certs/ca.crt \
        -days 365 -sha256 \
        -subj "/CN=Wisecow Local CA" \
        -addext "basicConstraints=critical,CA:TRUE" \
        -addext "keyUsage=critical,keyCertSign,cRLSign"
fi

openssl req -new -newkey rsa:2048 -nodes \
    -keyout certs/tls.key \
    -out certs/tls.csr \
    -subj "/CN=wisecow.local"

openssl x509 -req \
    -in certs/tls.csr \
    -CA certs/ca.crt \
    -CAkey certs/ca.key \
    -CAcreateserial \
    -out certs/tls.crt \
    -days 90 -sha256 \
    -extfile <(printf '%s\n' \
        "basicConstraints=critical,CA:FALSE" \
        "subjectAltName=DNS:wisecow.local" \
        "keyUsage=critical,digitalSignature,keyEncipherment" \
        "extendedKeyUsage=serverAuth")

openssl verify -CAfile certs/ca.crt certs/tls.crt

kubectl create secret tls wisecow-tls \
    --namespace wisecow \
    --cert=certs/tls.crt \
    --key=certs/tls.key \
    --dry-run=client -o yaml | kubectl apply -f -

echo "Wisecow TLS certificate and Kubernetes Secret configured."
