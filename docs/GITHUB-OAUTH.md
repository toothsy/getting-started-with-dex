# GitHub OAuth Setup Guide

Step-by-step instructions to enable GitHub authentication in Dex.

## Overview

By default, Dex uses static passwords for demo purposes. To enable real GitHub authentication, you need to:

1. Create a GitHub OAuth App
2. Get Client ID and Client Secret
3. Configure Dex with these credentials

## Prerequisites

- GitHub account
- Dex deployed and accessible at `http://dex.localtest.me`

## Step 1: Create GitHub OAuth App

### 1.1 Navigate to GitHub Settings

1. Go to GitHub.com and sign in
2. Click your profile picture (top right) → **Settings**
3. Scroll down to **Developer settings** (bottom of left sidebar)
4. Click **OAuth Apps**
5. Click **New OAuth App** (or **Register a new application**)

### 1.2 Fill in Application Details

**Application name**: `Dex Local Demo` (or any name you like)

**Homepage URL**: `http://dex.localtest.me`

**Application description**: `Local Dex OIDC demo` (optional)

**Authorization callback URL**: `http://dex.localtest.me/callback`

> ⚠️ **Important**: The callback URL must be **exact**. Include the `/callback` path.

Click **Register application**.

### 1.3 Get Credentials

After registering, you'll see:

- **Client ID**: A string like `Iv1.a629d39c93e834a6`
- **Client secrets**: Click **Generate a new client secret**

**Copy both values immediately** - you'll need them in the next step.

> ⚠️ **Security Note**: Treat Client Secret like a password. Don't commit it to git!

## Step 2: Configure Dex

### 2.1 Create Secret File

```bash
cd /path/to/GettingStartedWithDex

# Copy example secret
cp kubernetes/dex/secret.yaml.example kubernetes/dex/secret.yaml
```

### 2.2 Add GitHub Credentials

Edit `kubernetes/dex/secret.yaml`:

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: github-client
  namespace: dex-system
type: Opaque
stringData:
  GITHUB_CLIENT_ID: "Iv1.YOUR_ACTUAL_CLIENT_ID"
  GITHUB_CLIENT_SECRET: "your_actual_client_secret_here"
```

Replace:
- `YOUR_ACTUAL_CLIENT_ID` with your Client ID
- `your_actual_client_secret_here` with your Client Secret

**Save the file.**

### 2.3 Update Dex ConfigMap

The ConfigMap is already configured to use GitHub OAuth. Verify it:

```bash
kubectl get configmap dex-config -n dex-system -o yaml
```

Look for:
```yaml
connectors:
  - type: github
    id: github
    name: GitHub
    config:
      clientID: $GITHUB_CLIENT_ID
      clientSecret: $GITHUB_CLIENT_SECRET
      redirectURI: http://dex.localtest.me/callback
```

If it's missing, add it to `kubernetes/dex/configmap.yaml` and apply.

### 2.4 Apply Secret and Restart Dex

```bash
# Create secret
kubectl apply -f kubernetes/dex/secret.yaml

# Update Dex deployment to use secret
kubectl patch deployment dex -n dex-system --type='json' -p='[
  {
    "op": "add",
    "path": "/spec/template/spec/containers/0/envFrom/-",
    "value": {
      "secretRef": {
        "name": "github-client"
      }
    }
  }
]'

# Restart Dex to pick up changes
kubectl rollout restart deployment dex -n dex-system

# Wait for Dex to be ready
kubectl wait --for=condition=Ready pod -l app.kubernetes.io/name=dex -n dex-system --timeout=120s
```

## Step 3: Test GitHub Login

### 3.1 Access Dex UI

Open: http://dex.localtest.me

You should see two login options:
1. **Log in with Email** (static passwords)
2. **Log in with GitHub** (your new OAuth app)

### 3.2 Login with GitHub

1. Click **Log in with GitHub**
2. GitHub will ask to authorize "Dex Local Demo"
3. Click **Authorize**
4. You'll be redirected back to Dex

Success! 🎉

## Optional: Restrict Access

By default, **any GitHub user** can authenticate via your Dex instance. To restrict access:

### Restrict to Organization

Edit `kubernetes/dex/configmap.yaml`:

```yaml
connectors:
  - type: github
    id: github
    name: GitHub
    config:
      clientID: $GITHUB_CLIENT_ID
      clientSecret: $GITHUB_CLIENT_SECRET
      redirectURI: http://dex.localtest.me/callback
      orgs:
        - name: your-org-name  # Only members of this org can login
```

### Restrict to Team

```yaml
connectors:
  - type: github
    id: github
    name: GitHub
    config:
      clientID: $GITHUB_CLIENT_ID
      clientSecret: $GITHUB_CLIENT_SECRET
      redirectURI: http://dex.localtest.me/callback
      orgs:
        - name: your-org-name
          teams:
            - team-name  # Only members of this team can login
```

Apply changes:
```bash
kubectl apply -f kubernetes/dex/configmap.yaml
kubectl rollout restart deployment dex -n dex-system
```

## Troubleshooting

### "Application not found" error

**Problem**: GitHub can't find your OAuth app.

**Solution**:
- Double-check callback URL: `http://dex.localtest.me/callback`
- Ensure app is registered under your GitHub account
- Try creating a new OAuth app

### "redirect_uri_mismatch" error

**Problem**: Callback URL in GitHub doesn't match Dex config.

**Solution**:
- In GitHub OAuth app settings, set: `http://dex.localtest.me/callback`
- In Dex ConfigMap, verify: `redirectURI: http://dex.localtest.me/callback`
- Both must be **exactly the same**

### "Invalid client credentials" error

**Problem**: Client ID or Secret is wrong.

**Solution**:
- Verify you copied the full Client ID and Secret
- No extra spaces or line breaks
- Generate a new Client Secret in GitHub if needed
- Re-apply secret: `kubectl apply -f kubernetes/dex/secret.yaml`

### GitHub button doesn't appear

**Problem**: Dex not loading connector config.

**Solution**:
```bash
# Check Dex logs
kubectl logs -n dex-system -l app.kubernetes.io/name=dex

# Look for connector loading errors
# Restart Dex
kubectl rollout restart deployment dex -n dex-system
```

### Environment variables not found

**Problem**: `$GITHUB_CLIENT_ID` appears in logs instead of actual value.

**Solution**:
```bash
# Verify secret exists
kubectl get secret github-client -n dex-system

# Check Dex pod has envFrom
kubectl get deployment dex -n dex-system -o yaml | grep -A 5 envFrom

# Should show secretRef to github-client
```

## Testing with a Client App

To test the full OIDC flow with the whoami app:

```bash
# The whoami app is already configured as a Dex client
# Access it at:
open http://whoami.localtest.me

# This will redirect to Dex for login
# Choose GitHub login
# After authentication, you'll see your user info
```

## Security Best Practices

For production deployments:

1. **Use HTTPS**: GitHub OAuth requires HTTPS in production
2. **Rotate secrets**: Change Client Secret regularly
3. **Restrict organizations**: Don't allow any GitHub user
4. **Use Kubernetes Secrets**: Store credentials securely
5. **Enable audit logs**: Track who logs in
6. **Set token expiration**: Configure appropriate TTLs

## Additional Connectors

Dex supports many identity providers:

- **Google**: https://dexidp.io/docs/connectors/google/
- **Microsoft**: https://dexidp.io/docs/connectors/microsoft/
- **LDAP**: https://dexidp.io/docs/connectors/ldap/
- **SAML**: https://dexidp.io/docs/connectors/saml/

Setup process is similar - create app in provider, get credentials, configure Dex.

## References

- [Dex GitHub Connector Docs](https://dexidp.io/docs/connectors/github/)
- [GitHub OAuth Apps Guide](https://docs.github.com/en/developers/apps/building-oauth-apps)
- [OIDC Specification](https://openid.net/specs/openid-connect-core-1_0.html)

---

Return to [main README](../README.md)
