#!/usr/bin/env bash
set -e

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== Generating self-signed certificates ===${NC}"
echo ""
echo -e "${YELLOW}Note: Self-signed certs cause browser warnings${NC}"
echo "For local dev, HTTP may be simpler. Continue? (y/N)"
read -r response

if [[ ! "$response" =~ ^([yY][eE][sS]|[yY])$ ]]; then
    echo "Certificate generation cancelled"
    exit 0
fi

CERT_DIR="./certs"
mkdir -p "${CERT_DIR}"

# Generate private key
openssl genrsa -out "${CERT_DIR}/tls.key" 2048

# Generate certificate
openssl req -new -x509 -sha256 \
    -key "${CERT_DIR}/tls.key" \
    -out "${CERT_DIR}/tls.crt" \
    -days 365 \
    -subj "/CN=*.localtest.me/O=DexDemo" \
    -addext "subjectAltName=DNS:dex.localtest.me,DNS:whoami.localtest.me,DNS:*.localtest.me"

echo -e "${GREEN}✓ Certificates generated in ${CERT_DIR}/${NC}"
echo ""
echo "Create Kubernetes secret with:"
echo "kubectl create secret tls dex-tls --cert=${CERT_DIR}/tls.crt --key=${CERT_DIR}/tls.key -n dex-system"
echo "kubectl create secret tls whoami-tls --cert=${CERT_DIR}/tls.crt --key=${CERT_DIR}/tls.key -n apps"
