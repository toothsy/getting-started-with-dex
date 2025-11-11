#!/usr/bin/env bash
# Test OIDC authentication flow with Dex
# This script demonstrates how to programmatically authenticate via Dex

set -e

# Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

# Configuration
DEX_URL="http://dex.localtest.me"
CLIENT_ID="example-app"
CLIENT_SECRET="ZXhhbXBsZS1hcHAtc2VjcmV0"
REDIRECT_URI="http://localhost:5555/callback"

echo -e "${BLUE}=== Dex OIDC Test Script ===${NC}"
echo ""
echo "This script tests the OIDC flow with Dex"
echo "Note: This is a simplified demo - real implementations use libraries"
echo ""

# Check if Dex is accessible
echo -e "${YELLOW}Checking Dex availability...${NC}"
if ! curl -s -f "${DEX_URL}/.well-known/openid-configuration" > /dev/null; then
    echo -e "${RED}Error: Cannot reach Dex at ${DEX_URL}${NC}"
    echo "Make sure Dex is running and accessible"
    exit 1
fi
echo -e "${GREEN}✓ Dex is accessible${NC}"
echo ""

# Get OIDC configuration
echo -e "${YELLOW}Fetching OIDC configuration...${NC}"
OIDC_CONFIG=$(curl -s "${DEX_URL}/.well-known/openid-configuration")
AUTH_ENDPOINT=$(echo "$OIDC_CONFIG" | grep -o '"authorization_endpoint":"[^"]*' | cut -d'"' -f4)
TOKEN_ENDPOINT=$(echo "$OIDC_CONFIG" | grep -o '"token_endpoint":"[^"]*' | cut -d'"' -f4)
JWKS_URI=$(echo "$OIDC_CONFIG" | grep -o '"jwks_uri":"[^"]*' | cut -d'"' -f4)

echo "Authorization Endpoint: $AUTH_ENDPOINT"
echo "Token Endpoint: $TOKEN_ENDPOINT"
echo "JWKS URI: $JWKS_URI"
echo ""

# Generate random state and nonce
STATE=$(openssl rand -hex 16)
NONCE=$(openssl rand -hex 16)

# Build authorization URL
AUTH_URL="${AUTH_ENDPOINT}?client_id=${CLIENT_ID}&redirect_uri=${REDIRECT_URI}&response_type=code&scope=openid%20email%20profile&state=${STATE}&nonce=${NONCE}"

echo -e "${BLUE}=== Manual Authentication Test ===${NC}"
echo ""
echo "To test authentication manually:"
echo ""
echo "1. Open this URL in your browser:"
echo -e "${GREEN}${AUTH_URL}${NC}"
echo ""
echo "2. Login with:"
echo "   Email: admin@example.com"
echo "   Password: password"
echo ""
echo "3. You'll be redirected to:"
echo "   ${REDIRECT_URI}?code=AUTHORIZATION_CODE&state=${STATE}"
echo ""
echo "4. Copy the 'code' parameter from the URL"
echo ""
echo "5. Exchange code for token:"
echo "   curl -X POST ${TOKEN_ENDPOINT} \\"
echo "     -d 'grant_type=authorization_code' \\"
echo "     -d 'code=AUTHORIZATION_CODE' \\"
echo "     -d 'client_id=${CLIENT_ID}' \\"
echo "     -d 'client_secret=${CLIENT_SECRET}' \\"
echo "     -d 'redirect_uri=${REDIRECT_URI}'"
echo ""

echo -e "${BLUE}=== Testing OIDC Discovery ===${NC}"
echo ""
echo "Supported scopes:"
echo "$OIDC_CONFIG" | grep -o '"scopes_supported":\[[^]]*\]' | sed 's/"scopes_supported"://; s/\[//; s/\]//; s/,/ /g'
echo ""

echo "Supported response types:"
echo "$OIDC_CONFIG" | grep -o '"response_types_supported":\[[^]]*\]' | sed 's/"response_types_supported"://; s/\[//; s/\]//; s/,/ /g'
echo ""

echo "Supported grant types:"
echo "$OIDC_CONFIG" | grep -o '"grant_types_supported":\[[^]]*\]' | sed 's/"grant_types_supported"://; s/\[//; s/\]//; s/,/ /g'
echo ""

echo -e "${GREEN}=== Test Complete ===${NC}"
echo ""
echo "For automated testing, consider using OIDC client libraries:"
echo "- Go: github.com/coreos/go-oidc"
echo "- Python: authlib"
echo "- Node.js: openid-client"
echo "- Java: spring-security-oauth2-client"
