#!/usr/bin/env bash
set -e

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== Deploying infrastructure with Helmfile ===${NC}"

# Check prerequisites
echo "Checking prerequisites..."
command -v helm >/dev/null 2>&1 || {
  echo "Error: helm required but not installed"
  exit 1
}
command -v helmfile >/dev/null 2>&1 || {
  echo "Error: helmfile required but not installed"
  exit 1
}
command -v kubectl >/dev/null 2>&1 || {
  echo "Error: kubectl required but not installed"
  exit 1
}

# Check if cluster exists
if ! kubectl cluster-info &>/dev/null; then
  echo -e "${YELLOW}No cluster found. Run ./scripts/01-setup-cluster.sh first${NC}"
  exit 1
fi

# Create namespaces
echo "Creating namespaces..."
kubectl create namespace dex-system --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace kong-system --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace apps --dry-run=client -o yaml | kubectl apply -f -

# Apply Kubernetes manifests
echo "Applying Kubernetes manifests..."
if [ -f kubernetes/dex/secret.yaml ]; then
  kubectl apply -f kubernetes/dex/secret.yaml
else
  echo -e "${YELLOW}Note: kubernetes/dex/secret.yaml not found. GitHub OAuth will not work.${NC}"
  echo -e "${YELLOW}      Copy secret.yaml.example and add your credentials if needed.${NC}"
fi

kubectl apply -f ../kubernetes/dex/configmap.yaml

# Deploy with Helmfile
echo "Deploying components with Helmfile..."
echo -e "${BLUE}This may take several minutes...${NC}"
cd ..
helmfile sync

# Wait for deployments
echo "Waiting for PostgreSQL to be ready..."
kubectl wait --for=condition=Ready pod -l app.kubernetes.io/name=postgresql -n dex-system --timeout=300s

echo "Waiting for Dex to be ready..."
kubectl wait --for=condition=Ready pod -l app.kubernetes.io/name=dex -n dex-system --timeout=300s

echo "Waiting for Kong to be ready..."
kubectl wait --for=condition=Ready pod -l app.kubernetes.io/name=kong -n kong-system --timeout=300s

# Apply ingress resources
echo "Applying Ingress resources..."
kubectl apply -f kubernetes/ingress/

# Apply sample app
echo "Deploying sample whoami app..."
kubectl apply -f kubernetes/whoami/

echo "Waiting for whoami to be ready..."
kubectl wait --for=condition=Ready pod -l app=whoami -n apps --timeout=120s

echo ""
echo -e "${GREEN}✓ All components deployed successfully!${NC}"
echo ""
echo "Access endpoints:"
echo "  Dex UI: http://dex.localtest.me"
echo "  Whoami: http://whoami.localtest.me"
echo ""
echo "Test credentials:"
echo "  Email: admin@example.com"
echo "  Password: password"
echo ""
echo -e "${BLUE}Note: Add '127.0.0.1 dex.localtest.me whoami.localtest.me' to /etc/hosts if needed${NC}"
echo -e "${GREEN}Next: See README.md for testing authentication flow${NC}"
