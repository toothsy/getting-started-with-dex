# Kubernetes Concepts for Beginners

Complete guide to understanding Kubernetes resources used in this project.

## Table of Contents

- [What is Kubernetes?](#what-is-kubernetes)
- [Core Resources](#core-resources)
  - [Pods](#pods)
  - [Deployments](#deployments)
  - [Services](#services)
  - [Ingress](#ingress)
  - [ConfigMaps](#configmaps)
  - [Secrets](#secrets)
  - [Namespaces](#namespaces)
- [OIDC & Authentication](#oidc--authentication)
- [Helm & Helmfile](#helm--helmfile)

## What is Kubernetes?

**Kubernetes (K8s)** is a container orchestration platform. It automates deployment, scaling, and management of containerized applications.

### Why Kubernetes?

Without Kubernetes:
- Manually start/stop containers on servers
- Handle failures manually
- Manually configure networking between containers
- Manually scale up/down based on load

With Kubernetes:
- Declare desired state ("I want 3 replicas of my app")
- K8s maintains that state automatically
- Auto-restart failed containers
- Auto-scale based on load
- Service discovery and load balancing built-in

### Key Concepts

- **Declarative**: You describe what you want, not how to do it
- **Self-healing**: Automatically replaces failed containers
- **Portable**: Runs anywhere (cloud, on-prem, laptop)

## Core Resources

### Pods

**What**: Smallest deployable unit. Group of one or more containers.

**Why**: Containers in a Pod share network and storage, can communicate via localhost.

**Example**:
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: my-pod
spec:
  containers:
    - name: nginx
      image: nginx:latest
      ports:
        - containerPort: 80
```

**In this project**: Each component (Dex, PostgreSQL, Kong) runs in Pods.

**Key points**:
- Pods are ephemeral (temporary)
- If a Pod dies, it's replaced with a new one (new IP)
- Usually don't create Pods directly (use Deployments instead)

### Deployments

**What**: Manages a set of identical Pods. Ensures desired number are running.

**Why**: Handles Pod lifecycle, updates, scaling, rollbacks.

**Example**:
```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: whoami
spec:
  replicas: 3  # Run 3 identical Pods
  selector:
    matchLabels:
      app: whoami
  template:
    metadata:
      labels:
        app: whoami
    spec:
      containers:
        - name: whoami
          image: containous/whoami
```

**In this project**:
- `kubernetes/whoami/deployment.yaml` - Manages whoami Pods
- Dex and PostgreSQL Deployments created by Helm charts

**Key points**:
- Automatically replaces failed Pods
- Can scale up/down: `kubectl scale deployment whoami --replicas=5`
- Handles rolling updates (zero downtime deployments)

### Services

**What**: Stable network endpoint to access Pods.

**Why**: Pods have dynamic IPs. Services provide consistent DNS name.

**Types**:
- **ClusterIP** (default): Internal only, accessible within cluster
- **NodePort**: Accessible from node IP:port
- **LoadBalancer**: External load balancer (cloud providers)

**Example**:
```yaml
apiVersion: v1
kind: Service
metadata:
  name: whoami
spec:
  type: ClusterIP
  selector:
    app: whoami  # Route to Pods with this label
  ports:
    - port: 80        # Service port
      targetPort: 80  # Pod port
```

**In this project**:
- `kubernetes/whoami/service.yaml` - Exposes whoami Pods
- Dex service: `dex.dex-system.svc.cluster.local`
- PostgreSQL service: `postgresql.dex-system.svc.cluster.local`

**Key points**:
- DNS format: `<service-name>.<namespace>.svc.cluster.local`
- Load balances across Pods automatically
- Service IP never changes (even if Pods die)

### Ingress

**What**: HTTP/S routing rules. Exposes services externally.

**Why**: Single entry point for multiple services. Host/path-based routing.

**Example**:
```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: dex
spec:
  rules:
    - host: dex.localtest.me
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: dex
                port:
                  number: 5556
```

**How it works**:
```
User → http://dex.localtest.me
  ↓
Ingress Controller (Kong)
  ↓ (routes based on hostname)
Dex Service
  ↓
Dex Pod
```

**In this project**:
- `kubernetes/ingress/dex-ingress.yaml` - Routes to Dex
- `kubernetes/ingress/whoami-ingress.yaml` - Routes to whoami
- Kong acts as Ingress Controller

**Key points**:
- Ingress is just rules (YAML)
- Ingress Controller implements rules (Kong, nginx, etc.)
- One Ingress Controller can handle multiple Ingress resources

### ConfigMaps

**What**: Store configuration data as key-value pairs.

**Why**: Separate config from container images. Easy to update without rebuilding.

**Example**:
```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-config
data:
  database_url: "postgresql://localhost/mydb"
  log_level: "info"
```

**Usage in Pod**:
```yaml
spec:
  containers:
    - name: app
      envFrom:
        - configMapRef:
            name: app-config
```

**In this project**:
- `kubernetes/dex/configmap.yaml` - Dex configuration
- Contains connectors, static clients, static users

**Key points**:
- Not encrypted (use Secrets for sensitive data)
- Can be mounted as files or environment variables
- Changes require Pod restart to take effect

### Secrets

**What**: Store sensitive data (passwords, tokens, certificates).

**Why**: Keep secrets out of container images and config files.

**Example**:
```yaml
apiVersion: v1
kind: Secret
metadata:
  name: db-credentials
type: Opaque
stringData:
  username: admin
  password: super-secret
```

**In this project**:
- `kubernetes/dex/secret.yaml.example` - GitHub OAuth credentials
- PostgreSQL passwords (created by Helm chart)

**Key points**:
- Base64 encoded (NOT encrypted by default)
- In production, use encryption at rest
- Never commit secrets to git!

### Namespaces

**What**: Virtual clusters within a physical cluster. Isolate resources.

**Why**: Organize resources, multi-tenancy, apply policies per namespace.

**Example**:
```bash
kubectl create namespace my-app
kubectl get pods -n my-app
```

**In this project**:
- `dex-system` - Dex and PostgreSQL
- `kong-system` - Kong Ingress Controller
- `apps` - Sample applications (whoami)

**Key points**:
- Resources in different namespaces are isolated
- Services can communicate across namespaces via DNS
- Many resources are namespaced (Pods, Services, etc.)
- Some are cluster-wide (Nodes, Namespaces, PersistentVolumes)

## OIDC & Authentication

### What is OIDC?

**OpenID Connect (OIDC)** is an authentication layer on top of OAuth 2.0.

**OAuth 2.0**: Authorization protocol ("Can user X access resource Y?")
**OIDC**: Authentication protocol ("Who is this user?")

### OIDC Flow

```
1. User → App: "Login"
2. App → Dex: "Authenticate this user"
3. Dex → User: "Choose login method (GitHub, email, etc.)"
4. User → GitHub: "Login with GitHub"
5. GitHub → Dex: "User authenticated, here's their info"
6. Dex → App: "Here's an ID token for this user"
7. App → User: "Welcome, [user]!"
```

### OIDC Components

- **Provider**: Service that authenticates users (Dex)
- **Client**: Application requesting authentication (whoami app)
- **User**: Person logging in
- **ID Token**: JWT containing user identity
- **Access Token**: Permission to access resources

### Why Dex?

Dex acts as a **portal** to multiple identity providers:
- Don't want to integrate GitHub, Google, LDAP separately
- Dex provides one OIDC interface
- Connect Dex to multiple "connectors" (identity sources)

## Helm & Helmfile

### What is Helm?

**Helm** is a package manager for Kubernetes. Like `apt` for Ubuntu or `brew` for macOS.

**Helm Chart**: Package of Kubernetes YAML templates.

**Why Helm?**:
- Reusable packages (don't write YAML from scratch)
- Templating (customize via values)
- Versioning & rollback
- Community charts (PostgreSQL, nginx, etc.)

**Example**:
```bash
# Install PostgreSQL chart
helm install my-db bitnami/postgresql --set auth.password=secret
```

### What is Helmfile?

**Helmfile** orchestrates multiple Helm charts.

**Why Helmfile?**:
- Deploy multiple charts in correct order
- Manage dependencies
- Single source of truth (helmfile.yaml)

**In this project**: `helmfile.yaml` deploys PostgreSQL → Dex → Kong in order.

### Helm Values

Customize charts without modifying templates:

```yaml
# postgresql-values.yaml
auth:
  password: mypassword
resources:
  limits:
    memory: 256Mi
```

```bash
helm install my-db bitnami/postgresql -f postgresql-values.yaml
```

**In this project**: Each component has a values file in `helm-values/`.

## Common kubectl Commands

```bash
# Get resources
kubectl get pods                    # Pods in default namespace
kubectl get pods -A                 # All namespaces
kubectl get svc -n dex-system      # Services in dex-system

# Describe (detailed info)
kubectl describe pod <pod-name> -n dex-system

# Logs
kubectl logs <pod-name> -n dex-system
kubectl logs -f <pod-name>         # Follow logs

# Execute commands in Pod
kubectl exec -it <pod-name> -- /bin/sh

# Delete resources
kubectl delete pod <pod-name>
kubectl delete -f file.yaml

# Apply configuration
kubectl apply -f file.yaml
kubectl apply -f directory/

# Port forwarding (access Pod from localhost)
kubectl port-forward pod/<pod-name> 8080:80
```

## Resource Hierarchy

```
Cluster
 ├── Namespace: dex-system
 │    ├── Deployment: dex
 │    │    └── Pod: dex-xxxxx
 │    ├── Deployment: postgresql
 │    │    └── Pod: postgresql-xxxxx
 │    ├── Service: dex
 │    ├── Service: postgresql
 │    └── ConfigMap: dex-config
 │
 ├── Namespace: kong-system
 │    ├── Deployment: kong
 │    │    └── Pod: kong-xxxxx
 │    └── Service: kong-proxy
 │
 └── Namespace: apps
      ├── Deployment: whoami
      │    └── Pod: whoami-xxxxx
      └── Service: whoami
```

## Labels & Selectors

Labels are key-value pairs attached to resources:

```yaml
metadata:
  labels:
    app: whoami
    environment: dev
    tier: frontend
```

Selectors query resources by labels:

```yaml
# Service selects Pods with app=whoami
selector:
  app: whoami

# Deployment manages Pods with app=whoami
selector:
  matchLabels:
    app: whoami
```

**Common labels**:
- `app`: Application name
- `version`: Version/release
- `component`: Role (database, frontend, etc.)
- `managed-by`: Tool that manages resource (Helm, etc.)

## Next Steps

- [Kubernetes Documentation](https://kubernetes.io/docs/home/)
- [Kubernetes Basics Tutorial](https://kubernetes.io/docs/tutorials/kubernetes-basics/)
- [Helm Quickstart](https://helm.sh/docs/intro/quickstart/)
- [OIDC Explained](https://openid.net/connect/)

---

Return to [main README](../README.md)
