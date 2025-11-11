# Getting Started with Dex on Kubernetes

Complete beginner-friendly guide to deploying Dex (OpenID Connect Provider) on a local Kubernetes cluster using Kind and Kong Gateway.

## 📚 What You'll Learn

- **Kubernetes basics**: Pods, Services, Deployments, Ingress, ConfigMaps
- **Identity & Authentication**: OIDC (OpenID Connect) flow
- **Dex**: Identity service that connects to multiple auth providers
- **Kong**: API Gateway and Ingress Controller
- **Local development**: Running Kubernetes on your laptop with Kind

## 🎯 Project Purpose

This is a **demo/educational project** showing how to implement authentication in Kubernetes using Dex as an OIDC provider. Perfect for developers new to Kubernetes who need to understand authentication flows.

**Not production-ready** - simplified for learning purposes.

## 🏗️ Architecture

```
┌─────────────┐
│   Browser   │
└──────┬──────┘
       │ http://whoami.localtest.me
       ▼
┌─────────────────────────────────┐
│   Kong Ingress Controller       │
│   (Routes traffic)              │
└────┬────────────────────┬───────┘
     │                    │
     │ /callback          │ /
     ▼                    ▼
┌─────────────┐    ┌──────────────┐
│     Dex     │    │   Whoami     │
│   (OIDC)    │    │  (Demo App)  │
└──────┬──────┘    └──────────────┘
       │
       ▼
┌─────────────┐
│ PostgreSQL  │
│  (Storage)  │
└─────────────┘
```

### Components

- **Kind**: Kubernetes cluster running in Docker
- **Dex**: OIDC identity provider (authenticates users)
- **PostgreSQL**: Database backend for Dex
- **Kong**: Ingress controller (routes HTTP traffic)
- **Whoami**: Simple demo app to test auth flow

## 📋 Prerequisites

### Required Tools

Install these before starting:

| Tool | Purpose | Installation |
|------|---------|-------------|
| **Docker** | Runs Kind cluster | [Install Docker](https://docs.docker.com/get-docker/) |
| **Kind** | Kubernetes in Docker | `brew install kind` or [Install Guide](https://kind.sigs.k8s.io/docs/user/quick-start/#installation) |
| **kubectl** | Kubernetes CLI | `brew install kubectl` or [Install Guide](https://kubernetes.io/docs/tasks/tools/) |
| **Helm** | Kubernetes package manager | `brew install helm` or [Install Guide](https://helm.sh/docs/intro/install/) |
| **Helmfile** | Deploy multiple Helm charts | `brew install helmfile` or [Install Guide](https://github.com/helmfile/helmfile#installation) |

### Verify Installation

```bash
docker --version          # Should show Docker version
kind --version           # Should show kind version
kubectl version --client # Should show kubectl version
helm version             # Should show Helm version
helmfile --version       # Should show Helmfile version
```

### System Requirements

- **RAM**: 4GB minimum, 8GB recommended
- **Disk**: 10GB free space
- **OS**: macOS, Linux, or Windows with WSL2

## 🚀 Quick Start

Three commands to get everything running:

```bash
# 1. Create Kind cluster
./scripts/01-setup-cluster.sh

# 2. Deploy all components
./scripts/02-deploy-infrastructure.sh

# 3. Access Dex UI
open http://dex.localtest.me
```

That's it! 🎉

## 📖 Detailed Setup Guide

### Step 1: Create Kubernetes Cluster

```bash
./scripts/01-setup-cluster.sh
```

**What this does:**
- Creates a Kind cluster named `dex-demo`
- Configures port mappings for HTTP (80) and HTTPS (443)
- Enables Ingress support

**Verify cluster:**
```bash
kubectl get nodes
# Should show 1 control-plane node in Ready state
```

### Step 2: Deploy Infrastructure

```bash
./scripts/02-deploy-infrastructure.sh
```

**What this does:**
1. Creates namespaces (`dex-system`, `kong-system`, `apps`)
2. Deploys PostgreSQL database
3. Deploys Dex OIDC provider
4. Deploys Kong Ingress Controller
5. Deploys whoami demo app
6. Creates Ingress resources

**This takes 3-5 minutes**. Watch progress:
```bash
kubectl get pods -A
```

All pods should show `Running` status.

### Step 3: Access Applications

Add to `/etc/hosts` (may not be needed on macOS):
```bash
echo "127.0.0.1 dex.localtest.me whoami.localtest.me" | sudo tee -a /etc/hosts
```

**Access points:**
- **Dex UI**: http://dex.localtest.me
- **Whoami App**: http://whoami.localtest.me

> **Note**: `localtest.me` is a real domain that resolves to 127.0.0.1, perfect for local development.

## 🔐 Testing Authentication

### Using Static Passwords

Dex comes pre-configured with demo users:

1. Go to http://dex.localtest.me
2. Click "Log in with Email"
3. Use credentials:
   - **Email**: `admin@example.com`
   - **Password**: `password`

### Using GitHub OAuth

See [docs/GITHUB-OAUTH.md](docs/GITHUB-OAUTH.md) for step-by-step instructions.

## 🔍 Understanding the Components

### What is Dex?

Dex is an **identity service** that uses OpenID Connect (OIDC) to authenticate users. Instead of each app managing its own user database, Dex acts as a central authentication portal.

**Key concepts:**
- **OIDC Provider**: Service that authenticates users
- **Connectors**: Link to identity providers (GitHub, Google, LDAP, etc.)
- **Static Clients**: Apps that can use Dex for authentication

### What is Kubernetes?

Kubernetes (K8s) is a container orchestration platform. It manages Docker containers across multiple machines.

**Core concepts** (see [docs/CONCEPTS.md](docs/CONCEPTS.md) for details):
- **Pod**: Group of containers that run together
- **Deployment**: Manages replicas of Pods
- **Service**: Network endpoint to access Pods
- **Ingress**: HTTP routing rules
- **ConfigMap**: Configuration data
- **Secret**: Sensitive data (passwords, tokens)

### What is Kong?

Kong is an **API Gateway** that can act as a Kubernetes Ingress Controller. It routes external HTTP/S traffic to services inside your cluster.

**In this project:**
- Listens on ports 80/443
- Routes `dex.localtest.me` → Dex service
- Routes `whoami.localtest.me` → Whoami service

## 📁 Project Structure

```
.
├── README.md                      # This file
├── helmfile.yaml                  # Orchestrates Helm deployments
├── scripts/
│   ├── 01-setup-cluster.sh       # Create Kind cluster
│   ├── 02-deploy-infrastructure.sh # Deploy everything
│   ├── 03-cleanup.sh             # Tear down cluster
│   └── generate-certs.sh         # Generate self-signed certs (optional)
├── kind/
│   └── cluster-config.yaml       # Kind cluster config
├── helm-values/
│   ├── dex-values.yaml           # Dex configuration
│   ├── postgresql-values.yaml    # PostgreSQL config
│   └── kong-values.yaml          # Kong config
├── kubernetes/
│   ├── dex/
│   │   ├── configmap.yaml        # Dex detailed config
│   │   └── secret.yaml.example   # GitHub OAuth template
│   ├── ingress/
│   │   ├── dex-ingress.yaml      # Expose Dex
│   │   └── whoami-ingress.yaml   # Expose whoami
│   └── whoami/
│       ├── deployment.yaml       # Whoami app
│       └── service.yaml          # Whoami service
├── docs/
│   ├── CONCEPTS.md               # Kubernetes basics
│   ├── GITHUB-OAUTH.md          # GitHub OAuth setup
│   ├── TROUBLESHOOTING.md       # Common issues
│   └── ARCHITECTURE.md          # System architecture
└── examples/
    ├── test-auth.sh              # Test OIDC flow
    └── sample-client-config.yaml # Example client config
```

## 🛠️ Common Tasks

### View Logs

```bash
# Dex logs
kubectl logs -n dex-system -l app.kubernetes.io/name=dex -f

# Kong logs
kubectl logs -n kong-system -l app.kubernetes.io/name=kong -f

# PostgreSQL logs
kubectl logs -n dex-system -l app.kubernetes.io/name=postgresql -f
```

### Restart a Component

```bash
# Restart Dex
kubectl rollout restart deployment dex -n dex-system

# Restart Kong
kubectl rollout restart deployment kong-kong -n kong-system
```

### Update Dex Configuration

1. Edit `kubernetes/dex/configmap.yaml`
2. Apply changes:
   ```bash
   kubectl apply -f kubernetes/dex/configmap.yaml
   kubectl rollout restart deployment dex -n dex-system
   ```

### Check Resource Status

```bash
# All pods
kubectl get pods -A

# Services
kubectl get svc -A

# Ingress resources
kubectl get ingress -A
```

## 🐛 Troubleshooting

### Pods Not Starting

Check pod status:
```bash
kubectl get pods -n dex-system
kubectl describe pod <pod-name> -n dex-system
```

### Can't Access Dex UI

1. Check Kong is running:
   ```bash
   kubectl get pods -n kong-system
   ```

2. Check Ingress:
   ```bash
   kubectl get ingress -n dex-system
   ```

3. Verify DNS:
   ```bash
   ping dex.localtest.me
   # Should resolve to 127.0.0.1
   ```

### Database Connection Issues

Check PostgreSQL is ready:
```bash
kubectl get pods -n dex-system -l app.kubernetes.io/name=postgresql
```

See [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) for more solutions.

## 🧹 Cleanup

Remove everything:
```bash
./scripts/03-cleanup.sh
```

This deletes the entire Kind cluster and all resources.

## 📚 Learning Resources

- [Kubernetes Basics](https://kubernetes.io/docs/tutorials/kubernetes-basics/)
- [Dex Documentation](https://dexidp.io/docs/)
- [Kong Ingress Controller](https://docs.konghq.com/kubernetes-ingress-controller/)
- [OIDC Explained](https://openid.net/connect/)

## 🎓 Next Steps

After completing this tutorial, try:

1. **Add more identity providers**: Google, LDAP, SAML
2. **Integrate with real apps**: Deploy an app that uses Dex for auth
3. **Use kubectl with OIDC**: Configure kubectl to authenticate via Dex
4. **Add OAuth2 Proxy**: Put authentication in front of any app
5. **Explore Kong plugins**: Rate limiting, authentication, etc.

## ⚠️ Important Notes

- **Not for production**: This setup uses default passwords, no TLS, etc.
- **Local only**: Designed for `localhost` development
- **Learning tool**: Focus is on understanding concepts, not security
- **GitHub OAuth**: Requires manual setup (see docs/GITHUB-OAUTH.md)

## 🤝 Contributing

Found an issue or want to improve this guide? Contributions welcome!

## 📄 License

MIT License - Feel free to use for learning and teaching.

---

**Questions?** Check [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) or open an issue.
