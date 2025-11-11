# Troubleshooting Guide

Common issues and solutions for the Dex on Kubernetes demo project.

## Table of Contents

- [Cluster Issues](#cluster-issues)
- [Deployment Issues](#deployment-issues)
- [Networking Issues](#networking-issues)
- [Dex Issues](#dex-issues)
- [PostgreSQL Issues](#postgresql-issues)
- [Kong Issues](#kong-issues)
- [General Debugging](#general-debugging)

## Cluster Issues

### Kind cluster won't create

**Symptoms**:
```
ERROR: failed to create cluster: ...
```

**Possible causes & solutions**:

1. **Docker not running**
   ```bash
   # Check Docker status
   docker ps

   # Start Docker Desktop (macOS)
   open -a Docker
   ```

2. **Port 80/443 already in use**
   ```bash
   # Check what's using port 80
   sudo lsof -i :80
   sudo lsof -i :443

   # Stop the service using those ports
   # Or edit kind/cluster-config.yaml to use different ports
   ```

3. **Insufficient resources**
   - Increase Docker Desktop resources (macOS: Docker → Preferences → Resources)
   - Minimum: 4GB RAM, 2 CPUs

4. **Previous cluster still exists**
   ```bash
   # Delete old cluster
   kind delete cluster --name dex-demo

   # Recreate
   ./scripts/01-setup-cluster.sh
   ```

### Can't connect to cluster

**Symptoms**:
```
The connection to the server localhost:8080 was refused
```

**Solutions**:
```bash
# Verify cluster exists
kind get clusters

# Get kubeconfig
kind get kubeconfig --name dex-demo

# Set context
kubectl cluster-info --context kind-dex-demo

# If still fails, recreate cluster
kind delete cluster --name dex-demo
./scripts/01-setup-cluster.sh
```

## Deployment Issues

### Helmfile sync fails

**Symptoms**:
```
Error: failed to download "bitnami/postgresql"
```

**Solutions**:
```bash
# Update Helm repos
helm repo add bitnami https://charts.bitnami.com/bitnami
helm repo add dex https://charts.dexidp.io
helm repo add kong https://charts.konghq.com
helm repo update

# Try helmfile again
helmfile sync
```

### Pods stuck in "Pending" state

**Symptoms**:
```bash
kubectl get pods -A
# Shows STATUS: Pending
```

**Check events**:
```bash
kubectl describe pod <pod-name> -n <namespace>
```

**Common causes**:

1. **Insufficient resources**
   ```bash
   kubectl describe nodes
   # Look for resource pressure
   ```
   Solution: Increase Docker resources

2. **PVC not bound**
   ```bash
   kubectl get pvc -A
   # Look for STATUS: Pending
   ```
   Solution: Check storage class exists
   ```bash
   kubectl get storageclass
   ```

3. **Image pull errors**
   ```bash
   kubectl describe pod <pod-name> -n <namespace>
   # Look for ImagePullBackOff
   ```
   Solution: Check internet connection, image name

### Pods stuck in "CrashLoopBackOff"

**Symptoms**:
```bash
kubectl get pods -A
# Shows RESTARTS increasing, STATUS: CrashLoopBackOff
```

**Check logs**:
```bash
kubectl logs <pod-name> -n <namespace>
kubectl logs <pod-name> -n <namespace> --previous
```

**Common causes**:

1. **Configuration error**
   - Check ConfigMap syntax
   - Verify environment variables
   - Check secrets exist

2. **Database connection failed** (Dex)
   ```bash
   # Verify PostgreSQL is running
   kubectl get pods -n dex-system -l app.kubernetes.io/name=postgresql

   # Check PostgreSQL logs
   kubectl logs -n dex-system -l app.kubernetes.io/name=postgresql
   ```

3. **Missing dependencies**
   - Ensure PostgreSQL is ready before Dex starts
   - Use helmfile which handles order automatically

## Networking Issues

### Can't access dex.localtest.me

**Symptoms**:
- Browser shows "Site can't be reached"
- `curl http://dex.localtest.me` fails

**Troubleshooting steps**:

1. **Check DNS resolution**
   ```bash
   ping dex.localtest.me
   # Should resolve to 127.0.0.1

   nslookup dex.localtest.me
   # Should return 127.0.0.1
   ```

   If not resolving, add to `/etc/hosts`:
   ```bash
   echo "127.0.0.1 dex.localtest.me whoami.localtest.me" | sudo tee -a /etc/hosts
   ```

2. **Check Kong is running**
   ```bash
   kubectl get pods -n kong-system
   # All pods should be Running

   kubectl get svc -n kong-system
   # kong-kong-proxy should exist
   ```

3. **Check port forwarding**
   ```bash
   # Kind should map container port 80 to host port 80
   docker ps
   # Look for port mappings: 0.0.0.0:80->80/tcp
   ```

4. **Check Ingress**
   ```bash
   kubectl get ingress -n dex-system
   # Should show dex ingress with ADDRESS

   kubectl describe ingress dex -n dex-system
   # Check for errors
   ```

5. **Test Kong directly**
   ```bash
   # Port forward to Kong
   kubectl port-forward -n kong-system svc/kong-kong-proxy 8080:80

   # Test in another terminal
   curl -H "Host: dex.localtest.me" http://localhost:8080
   ```

### 502 Bad Gateway

**Symptoms**:
- Page loads but shows "502 Bad Gateway"

**Solutions**:

1. **Check backend service**
   ```bash
   # Verify Dex service exists
   kubectl get svc -n dex-system

   # Check service endpoints
   kubectl get endpoints dex -n dex-system
   # Should show IP addresses of Dex pods
   ```

2. **Check Dex is running**
   ```bash
   kubectl get pods -n dex-system -l app.kubernetes.io/name=dex
   # Should be Running

   kubectl logs -n dex-system -l app.kubernetes.io/name=dex
   # Check for errors
   ```

3. **Check service port**
   ```bash
   kubectl get svc dex -n dex-system -o yaml
   # Verify port is 5556
   ```

## Dex Issues

### Dex UI shows error page

**Check Dex logs**:
```bash
kubectl logs -n dex-system -l app.kubernetes.io/name=dex -f
```

**Common errors**:

1. **Database connection failed**
   ```
   failed to connect to database: ...
   ```

   Solution:
   ```bash
   # Check PostgreSQL is ready
   kubectl get pods -n dex-system -l app.kubernetes.io/name=postgresql

   # Test connection from Dex pod
   kubectl exec -it -n dex-system <dex-pod-name> -- sh
   nc -zv postgresql.dex-system.svc.cluster.local 5432
   ```

2. **Invalid configuration**
   ```
   failed to parse config: ...
   ```

   Solution:
   ```bash
   # Check ConfigMap syntax
   kubectl get configmap dex-config -n dex-system -o yaml

   # Validate YAML
   # Fix syntax errors
   kubectl apply -f kubernetes/dex/configmap.yaml
   kubectl rollout restart deployment dex -n dex-system
   ```

3. **Missing static client**
   ```
   unknown client_id: ...
   ```

   Solution: Add client to ConfigMap `staticClients` section

### Login doesn't work

**Check credentials**:
- Static password hash must be bcrypt
- Generate new hash:
  ```bash
  # Using htpasswd
  htpasswd -bnBC 10 "" password | tr -d ':\n'

  # Or online: https://bcrypt-generator.com/
  ```

**Verify connector config**:
```bash
kubectl get configmap dex-config -n dex-system -o yaml
# Check connectors section
```

## PostgreSQL Issues

### PostgreSQL won't start

**Check logs**:
```bash
kubectl logs -n dex-system -l app.kubernetes.io/name=postgresql
```

**Common issues**:

1. **PVC not bound**
   ```bash
   kubectl get pvc -n dex-system
   # Should be Bound
   ```

2. **Permission issues**
   ```
   initdb: could not change permissions of directory ...
   ```

   Solution: Enable volumePermissions in postgresql-values.yaml

3. **Out of disk space**
   ```bash
   kubectl describe node
   # Check disk pressure
   ```

### Can't connect to PostgreSQL

**Test connection**:
```bash
# From Dex pod
kubectl exec -it -n dex-system <dex-pod> -- sh
nc -zv postgresql.dex-system.svc.cluster.local 5432

# Or use psql
kubectl exec -it -n dex-system <postgresql-pod> -- psql -U dex -d dex
```

**Check service**:
```bash
kubectl get svc postgresql -n dex-system
kubectl get endpoints postgresql -n dex-system
```

## Kong Issues

### Kong pods CrashLooping

**Check logs**:
```bash
kubectl logs -n kong-system -l app.kubernetes.io/name=kong
```

**Common causes**:

1. **Invalid configuration**
   - Check kong-values.yaml syntax
   - Verify environment variables

2. **Port conflicts**
   - Ensure ports 80, 443 aren't used by other services

### Ingress not working

**Check Ingress Controller**:
```bash
# Verify Kong Ingress Controller is running
kubectl get pods -n kong-system -l app.kubernetes.io/component=ingress-controller

# Check logs
kubectl logs -n kong-system -l app.kubernetes.io/component=ingress-controller
```

**Verify Ingress class**:
```bash
kubectl get ingressclass
# Should show 'kong'

kubectl get ingress -A
# Check CLASS column shows 'kong'
```

## General Debugging

### View all resources

```bash
# Everything
kubectl get all -A

# Specific namespace
kubectl get all -n dex-system

# Include ConfigMaps, Secrets
kubectl get all,cm,secret -n dex-system
```

### Check events

```bash
# Cluster-wide events
kubectl get events -A --sort-by='.lastTimestamp'

# Namespace events
kubectl get events -n dex-system --sort-by='.lastTimestamp'
```

### Debug a specific pod

```bash
# Describe pod (shows events, config)
kubectl describe pod <pod-name> -n <namespace>

# View logs
kubectl logs <pod-name> -n <namespace>

# Follow logs
kubectl logs -f <pod-name> -n <namespace>

# Previous container logs (if crashed)
kubectl logs --previous <pod-name> -n <namespace>

# Execute commands in pod
kubectl exec -it <pod-name> -n <namespace> -- /bin/sh
```

### Check resource usage

```bash
# Node resources
kubectl top nodes

# Pod resources
kubectl top pods -A
```

### Reset everything

When all else fails:

```bash
# Delete cluster
./scripts/03-cleanup.sh

# Recreate from scratch
./scripts/01-setup-cluster.sh
./scripts/02-deploy-infrastructure.sh
```

## Getting Help

### Enable debug logging

**Dex**:
Edit `kubernetes/dex/configmap.yaml`:
```yaml
logger:
  level: debug
  format: json
```

**Kong**:
Edit `helm-values/kong-values.yaml`:
```yaml
env:
  log_level: debug
```

### Collect diagnostic info

```bash
# Cluster info
kubectl cluster-info dump > cluster-dump.txt

# Pod logs
kubectl logs -n dex-system --all-containers > dex-logs.txt
kubectl logs -n kong-system --all-containers > kong-logs.txt

# Resource state
kubectl get all -A -o yaml > all-resources.yaml
```

### Common kubectl tricks

```bash
# Watch resources (updates in real-time)
kubectl get pods -A -w

# Output as JSON/YAML
kubectl get pod <pod-name> -n <namespace> -o yaml

# Get specific field
kubectl get pod <pod-name> -n <namespace> -o jsonpath='{.status.phase}'

# List with custom columns
kubectl get pods -o custom-columns=NAME:.metadata.name,STATUS:.status.phase

# Dry run (test without applying)
kubectl apply -f file.yaml --dry-run=client
```

## Still stuck?

1. Check official docs:
   - [Dex Documentation](https://dexidp.io/docs/)
   - [Kong Ingress Controller](https://docs.konghq.com/kubernetes-ingress-controller/)
   - [Kind Documentation](https://kind.sigs.k8s.io/)

2. Search existing issues:
   - [Dex GitHub Issues](https://github.com/dexidp/dex/issues)
   - [Kong GitHub Issues](https://github.com/Kong/kubernetes-ingress-controller/issues)

3. Ask for help:
   - Include kubectl describe output
   - Include relevant logs
   - Describe steps to reproduce

---

Return to [main README](../README.md)
