#!/usr/bin/env bash
set -e

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

CLUSTER_NAME="dex-demo"

echo -e "${YELLOW}=== Cleaning up Dex demo environment ===${NC}"
echo ""
echo "This will delete the Kind cluster and all resources."
echo -e "${YELLOW}Continue? (y/N)${NC}"
read -r response

if [[ ! "$response" =~ ^([yY][eE][sS]|[yY])$ ]]; then
    echo "Cleanup cancelled"
    exit 0
fi

echo "Deleting Kind cluster..."
if kind get clusters | grep -q "^${CLUSTER_NAME}$"; then
    kind delete cluster --name "${CLUSTER_NAME}"
    echo -e "${GREEN}✓ Cluster deleted${NC}"
else
    echo -e "${YELLOW}Cluster '${CLUSTER_NAME}' not found${NC}"
fi

echo ""
echo -e "${GREEN}Cleanup complete!${NC}"
echo "To start over, run ./scripts/01-setup-cluster.sh"
