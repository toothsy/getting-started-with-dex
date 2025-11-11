#!/usr/bin/env bash
set -e

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== Setting up Kind cluster for Dex demo ===${NC}"

# Check prerequisites
echo "Checking prerequisites..."
command -v docker >/dev/null 2>&1 || {
  echo "Error: docker required but not installed"
  exit 1
}
command -v kind >/dev/null 2>&1 || {
  echo "Error: kind required but not installed"
  exit 1
}
command -v kubectl >/dev/null 2>&1 || {
  echo "Error: kubectl required but not installed"
  exit 1
}

# Cluster name
CLUSTER_NAME="dex-demo"

# Check if cluster already exists
if kind get clusters | grep -q "^${CLUSTER_NAME}$"; then
  echo -e "${YELLOW}Cluster '${CLUSTER_NAME}' already exists. Delete it? (y/N)${NC}"
  read -r response
  if [[ "$response" =~ ^([yY][eE][sS]|[yY])$ ]]; then
    echo "Deleting existing cluster..."
    kind delete cluster --name "${CLUSTER_NAME}"
  else
    echo "Using existing cluster"
    exit 0
  fi
fi

# Create cluster
echo "Creating Kind cluster with ingress support..."
kind create cluster --name "${CLUSTER_NAME}" --config ../kind/cluster-config.yaml

# Wait for cluster to be ready
echo "Waiting for cluster to be ready..."
kubectl wait --for=condition=Ready nodes --all --timeout=120s

echo -e "${GREEN}✓ Kind cluster '${CLUSTER_NAME}' created successfully${NC}"
echo ""
echo "Cluster info:"
kubectl cluster-info --context "kind-${CLUSTER_NAME}"
echo ""
echo -e "${GREEN}Next step: Run ./scripts/02-deploy-infrastructure.sh${NC}"
