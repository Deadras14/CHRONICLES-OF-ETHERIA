#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

if [[ ! -f "config/dev_tls/cert.pem" || ! -f "config/dev_tls/key.pem" ]]; then
  echo "Generating development TLS certificate in config/dev_tls/..."
  mkdir -p config/dev_tls
  openssl req -x509 -newkey rsa:2048 -nodes \
    -keyout config/dev_tls/key.pem \
    -out config/dev_tls/cert.pem \
    -days 365 -subj "/CN=127.0.0.1" \
    -addext "subjectAltName=IP:127.0.0.1,DNS:localhost"
fi

if [[ ! -x "./backend/backend" ]]; then
  echo "Building Go authentication backend..."
  (cd backend && go build -o backend .)
fi

echo "Starting Chronicles of Etheria Auth API (HTTPS) on https://127.0.0.1:8443 ..."
exec env TLS_ENABLED=true TLS_CERT_FILE=config/dev_tls/cert.pem TLS_KEY_FILE=config/dev_tls/key.pem PORT=8443 ./backend/backend
