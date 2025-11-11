# Architecture Documentation

Comprehensive overview of the Dex on Kubernetes demo project architecture.

## Table of Contents

- [System Overview](#system-overview)
- [Component Architecture](#component-architecture)
- [Network Flow](#network-flow)
- [Authentication Flow](#authentication-flow)
- [Data Flow](#data-flow)
- [Kubernetes Resources](#kubernetes-resources)

## System Overview

### High-Level Architecture

```
┌──────────────────────────────────────────────────────────────┐
│                         Local Machine                         │
│                                                               │
│  ┌────────────┐                                              │
│  │  Browser   │                                              │
│  └─────┬──────┘                                              │
│        │ HTTP                                                │
│        ▼                                                      │
│  ┌──────────────────────────────────────────────────────┐   │
│  │              Docker (Kind Cluster)                    │   │
│  │                                                        │   │
│  │  ┌─────────────────────────────────────────────────┐ │   │
│  │  │         Kong Ingress Controller                  │ │   │
│  │  │         (Port 80/443 exposed to host)           │ │   │
│  │  └───────┬──────────────────────┬──────────────────┘ │   │
│  │          │                      │                     │   │
│  │          ▼                      ▼                     │   │
│  │  ┌──────────────┐      ┌──────────────┐             │   │
│  │  │     Dex      │      │   Whoami     │             │   │
│  │  │  (Port 5556) │      │  (Port 80)   │             │   │
│  │  └──────┬───────┘      └──────────────┘             │   │
│  │         │                                             │   │
│  │         ▼                                             │   │
│  │  ┌──────────────┐                                    │   │
│  │  │ PostgreSQL   │                                    │   │
│  │  │ (Port 5432)  │                                    │   │
│  │  └──────────────┘                                    │   │
│  │                                                        │   │
│  └────────────────────────────────────────────────────────┘   │
│                                                               │
└───────────────────────────────────────────────────────────────┘
```

### Component Breakdown

| Component | Purpose | Technology | Namespace |
|-----------|---------|------------|-----------|
| **Kind** | Local Kubernetes cluster | Kubernetes in Docker | - |
| **Kong** | API Gateway & Ingress | Kong Gateway OSS | `kong-system` |
| **Dex** | OIDC Identity Provider | Dex | `dex-system` |
| **PostgreSQL** | Database for Dex | PostgreSQL 15 | `dex-system` |
| **Whoami** | Demo application | containous/whoami | `apps` |

## Component Architecture

### Kong Ingress Controller

```
┌─────────────────────────────────────────────┐
│           Kong Ingress Controller           │
├─────────────────────────────────────────────┤
│                                             │
│  ┌─────────────────┐  ┌─────────────────┐ │
│  │  Proxy Service  │  │ Admin API       │ │
│  │  (80/443)       │  │ (8001)          │ │
│  └────────┬────────┘  └─────────────────┘ │
│           │                                 │
│           ▼                                 │
│  ┌──────────────────────────────┐         │
│  │  Ingress Controller          │         │
│  │  - Watches Ingress resources │         │
│  │  - Updates Kong config       │         │
│  │  - Routes traffic            │         │
│  └──────────────────────────────┘         │
│                                             │
└─────────────────────────────────────────────┘
         │                    │
         │ Route based on     │
         │ hostname           │
         ▼                    ▼
   dex.localtest.me    whoami.localtest.me
```

**Key features**:
- DB-less mode (config via Kubernetes CRDs)
- NodePort service (accessible from host)
- Automatic Ingress resource watching

### Dex Architecture

```
┌──────────────────────────────────────────────┐
│                    Dex                        │
├───────────────────────────────────────────────┤
│                                               │
│  ┌─────────────────────────────────────────┐ │
│  │         HTTP Server (5556)              │ │
│  │  - UI for login                         │ │
│  │  - OAuth endpoints (/auth, /token)      │ │
│  │  - Callback handlers                    │ │
│  └────────────┬────────────────────────────┘ │
│               │                               │
│               ▼                               │
│  ┌─────────────────────────────────────────┐ │
│  │         OIDC Provider                   │ │
│  │  - Issues ID/Access tokens              │ │
│  │  - Validates clients                    │ │
│  │  - Manages sessions                     │ │
│  └────────┬──────────────┬─────────────────┘ │
│           │              │                   │
│           ▼              ▼                   │
│  ┌──────────────┐  ┌──────────────┐        │
│  │  Connectors  │  │  Storage     │        │
│  │  - GitHub    │  │  - PostgreSQL│        │
│  │  - Static PW │  │  - Sessions  │        │
│  └──────────────┘  └──────┬───────┘        │
│                            │                 │
└────────────────────────────┼─────────────────┘
                             │
                             ▼
                    ┌────────────────┐
                    │  PostgreSQL    │
                    │  Database      │
                    └────────────────┘
```

**Key features**:
- Multiple connectors (GitHub, static passwords)
- PostgreSQL for persistence
- OIDC/OAuth2 compliant
- Static client configuration

### PostgreSQL Architecture

```
┌──────────────────────────────────────┐
│         PostgreSQL Pod               │
├──────────────────────────────────────┤
│                                      │
│  ┌────────────────────────────────┐ │
│  │  PostgreSQL Server (5432)     │ │
│  │  - Database: dex              │ │
│  │  - User: dex                  │ │
│  └────────────┬───────────────────┘ │
│               │                     │
│               ▼                     │
│  ┌────────────────────────────────┐ │
│  │  Persistent Volume             │ │
│  │  - 1Gi storage                 │ │
│  │  - Survives pod restarts       │ │
│  └────────────────────────────────┘ │
│                                      │
└──────────────────────────────────────┘
```

**Key features**:
- Bitnami PostgreSQL chart
- Persistent storage
- Internal ClusterIP service

## Network Flow

### Ingress Traffic Flow

```
External Request
│
├─ http://dex.localtest.me/
│  │
│  ├─ 1. DNS resolves to 127.0.0.1 (localtest.me)
│  │
│  ├─ 2. Request hits localhost:80
│  │
│  ├─ 3. Kind port mapping → Container port 80
│  │
│  ├─ 4. Kong Proxy Service receives request
│  │
│  ├─ 5. Kong matches Ingress rule (host: dex.localtest.me)
│  │
│  ├─ 6. Kong routes to Service: dex.dex-system.svc.cluster.local:5556
│  │
│  ├─ 7. Service load balances to Dex Pod
│  │
│  └─ 8. Dex responds
│
└─ http://whoami.localtest.me/
   │
   └─ Same flow, routes to whoami.apps.svc.cluster.local:80
```

### Internal Service Communication

```
Dex Pod → PostgreSQL
│
├─ DNS: postgresql.dex-system.svc.cluster.local
│
├─ Resolves to PostgreSQL Service ClusterIP
│
├─ Service routes to PostgreSQL Pod
│
└─ Connection on port 5432
```

### Service DNS Format

```
<service-name>.<namespace>.svc.cluster.local

Examples:
- dex.dex-system.svc.cluster.local
- postgresql.dex-system.svc.cluster.local
- whoami.apps.svc.cluster.local
- kong-kong-proxy.kong-system.svc.cluster.local
```

## Authentication Flow

### OIDC Authorization Code Flow

```
1. User visits protected app
   │
   └─→ http://whoami.localtest.me
        │
        App needs to authenticate user
        │
        ▼

2. App redirects to Dex
   │
   └─→ http://dex.localtest.me/auth?client_id=whoami-client&...
        │
        Dex shows login page
        │
        ▼

3. User chooses login method
   │
   ├─→ Static Password → User enters email/password
   │                      Dex validates against bcrypt hash
   │
   └─→ GitHub OAuth → User clicks "Login with GitHub"
                      │
                      ├─→ Redirect to github.com/login/oauth/authorize
                      │
                      ├─→ User authorizes app on GitHub
                      │
                      ├─→ GitHub redirects back to Dex callback
                      │
                      └─→ Dex validates GitHub response
        │
        ▼

4. Dex generates authorization code
   │
   └─→ Redirect to app callback with code
        │
        http://whoami.localtest.me/callback?code=xxx
        │
        ▼

5. App exchanges code for tokens
   │
   └─→ POST http://dex.localtest.me/token
        │
        Body: code=xxx&client_id=whoami-client&client_secret=...
        │
        ▼

6. Dex returns tokens
   │
   └─→ Response:
        {
          "id_token": "eyJhbG...",      // JWT with user identity
          "access_token": "xxx",         // For API access
          "refresh_token": "xxx"         // To get new tokens
        }
        │
        ▼

7. App verifies ID token
   │
   ├─→ Validate signature (using Dex public keys)
   │
   ├─→ Verify claims (issuer, audience, expiration)
   │
   └─→ Extract user info (email, name, etc.)
        │
        ▼

8. User is authenticated
   │
   └─→ App creates session, shows protected content
```

### ID Token Structure

```json
{
  "iss": "http://dex.localtest.me",
  "sub": "CiQwOGE4Njg0Yi1kYjg4LTRiNzMtOTBhOS0zY2QxNjYxZjU0NjYSBWxvY2Fs",
  "aud": "whoami-client",
  "exp": 1635724800,
  "iat": 1635638400,
  "email": "admin@example.com",
  "email_verified": true,
  "name": "admin"
}
```

## Data Flow

### Dex Data Storage

```
PostgreSQL Tables:
│
├─ auth_code
│  └─ Temporary authorization codes
│
├─ auth_request
│  └─ Pending authentication requests
│
├─ refresh_token
│  └─ Long-lived refresh tokens
│
├─ keys
│  └─ Signing keys for tokens
│
├─ connector
│  └─ Connector state data
│
└─ offline_session
   └─ Offline access sessions
```

### ConfigMap Data

```
dex-config ConfigMap:
│
├─ connectors
│  ├─ GitHub OAuth config
│  └─ Connector-specific settings
│
├─ staticClients
│  └─ Allowed OAuth clients
│
├─ staticPasswords
│  └─ Demo user credentials
│
└─ storage
   └─ Database connection config
```

## Kubernetes Resources

### Resource Dependencies

```
Namespace: dex-system
│
├─ PostgreSQL
│  ├─ StatefulSet (created by Helm)
│  ├─ Service: postgresql
│  ├─ PersistentVolumeClaim: data-postgresql-0
│  └─ Secret: postgresql (credentials)
│
└─ Dex
   ├─ Deployment: dex
   ├─ Service: dex
   ├─ ConfigMap: dex-config
   ├─ Secret: github-client (optional)
   └─ Ingress: dex

Namespace: kong-system
│
└─ Kong
   ├─ Deployment: kong-kong
   ├─ Deployment: kong-controller
   ├─ Service: kong-kong-proxy (NodePort 80, 443)
   ├─ Service: kong-kong-admin (8001)
   ├─ ServiceAccount: kong
   └─ IngressClass: kong

Namespace: apps
│
└─ Whoami
   ├─ Deployment: whoami
   ├─ Service: whoami
   └─ Ingress: whoami
```

### Resource Labels

**Dex Pods**:
```yaml
labels:
  app.kubernetes.io/name: dex
  app.kubernetes.io/instance: dex
```

**Kong Pods**:
```yaml
labels:
  app.kubernetes.io/name: kong
  app.kubernetes.io/component: app
```

**Selectors use labels**:
```yaml
# Service selects Pods by label
selector:
  app: whoami

# Deployment manages Pods by label
selector:
  matchLabels:
    app: whoami
```

## Security Considerations

### Current Setup (Demo)

⚠️ **NOT production-ready**:

- HTTP only (no TLS)
- Default passwords
- Public localtest.me domain
- No network policies
- Permissive RBAC
- No pod security policies

### Production Requirements

For real deployments:

1. **TLS/HTTPS**: All traffic encrypted
2. **Strong secrets**: Random, rotated credentials
3. **Network policies**: Restrict pod-to-pod traffic
4. **RBAC**: Least privilege access
5. **Pod security**: Non-root containers, read-only filesystem
6. **Ingress security**: Rate limiting, authentication
7. **Database security**: Encrypted connections, backups
8. **Monitoring**: Logs, metrics, alerts

## Scaling Considerations

### Horizontal Scaling

**Can scale**:
- Dex (stateless, uses shared PostgreSQL)
- Kong (stateless in DB-less mode)
- Whoami (stateless demo app)

**Cannot easily scale**:
- PostgreSQL (requires replication setup)

**Example**:
```bash
# Scale Dex to 3 replicas
kubectl scale deployment dex -n dex-system --replicas=3

# Scale Kong
kubectl scale deployment kong-kong -n kong-system --replicas=2
```

### Resource Limits

Current limits (demo-friendly):

| Component | CPU Request | CPU Limit | Memory Request | Memory Limit |
|-----------|-------------|-----------|----------------|--------------|
| Dex | 100m | 200m | 64Mi | 128Mi |
| PostgreSQL | 100m | 250m | 128Mi | 256Mi |
| Kong | 100m | 500m | 128Mi | 512Mi |
| Whoami | 50m | 100m | 32Mi | 64Mi |

Production would require higher limits based on load.

## Monitoring & Observability

### Exposed Metrics

**Dex**:
- Endpoint: `http://dex.dex-system.svc.cluster.local:5558/metrics`
- Format: Prometheus

**Kong**:
- Prometheus plugin available
- Admin API: `http://kong-kong-admin.kong-system.svc.cluster.local:8001`

### Logging

All components log to stdout/stderr:

```bash
# View logs
kubectl logs -n dex-system -l app.kubernetes.io/name=dex
kubectl logs -n kong-system -l app.kubernetes.io/name=kong
kubectl logs -n dex-system -l app.kubernetes.io/name=postgresql
```

Production would aggregate logs (Elasticsearch, Loki, etc.)

## References

- [Dex Architecture](https://dexidp.io/docs/)
- [Kong Architecture](https://docs.konghq.com/gateway/latest/)
- [Kubernetes Architecture](https://kubernetes.io/docs/concepts/architecture/)
- [OIDC Specification](https://openid.net/specs/openid-connect-core-1_0.html)

---

Return to [main README](../README.md)
