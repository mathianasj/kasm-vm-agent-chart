# Hook Ordering Fix

## Problem

The error:
```
Error creating: pods "kasm-agents-kasm-agent-vm-token-injector-" is forbidden: 
error looking up service account kasm/kasm-agents-kasm-agent-vm-sa: 
serviceaccount "kasm-agents-kasm-agent-vm-sa" not found
```

This occurred because the token-injector Job (a pre-install hook) tried to run before the ServiceAccount was created.

## Root Cause

Helm hooks execute in this order:
1. **Pre-install/Pre-upgrade hooks** (with weights, lowest first)
2. **Regular resources** (ServiceAccount, ConfigMap, etc.)
3. Main chart resources (VirtualMachine, etc.)

The original configuration had:
- ❌ ServiceAccount: Regular resource (created in phase 2)
- ❌ ConfigMap: Regular resource (created in phase 2)
- ✅ Job: Pre-install hook with weight 0 (tried to run in phase 1)

The Job ran **before** the ServiceAccount and ConfigMap existed, causing the error.

## Solution

Made ServiceAccount, Role, RoleBinding, and ConfigMap into pre-install hooks with negative weights:

```yaml
# ServiceAccount, Role, RoleBinding, ConfigMap
annotations:
  helm.sh/hook: pre-install,pre-upgrade
  helm.sh/hook-weight: "-5"
  helm.sh/hook-delete-policy: before-hook-creation

# Job
annotations:
  helm.sh/hook: pre-install,pre-upgrade
  helm.sh/hook-weight: "0"
  helm.sh/hook-delete-policy: before-hook-creation
```

## New Execution Order

1. **Weight -5** (created first):
   - ServiceAccount
   - Role
   - RoleBinding
   - ConfigMap (cloud-init template)

2. **Weight 0** (runs after weight -5):
   - Job (token-injector)
   - Reads from ServiceAccount (for RBAC)
   - Reads from ConfigMap (for cloud-init template)
   - Reads from kasm-secrets (manager token)
   - Creates final cloud-init Secret

3. **Regular resources** (created after hooks complete):
   - VirtualMachine (uses the Secret created by the Job)

## Verification

Check hook ordering:
```bash
helm install test kasm-agent-vm-chart/ --namespace kasm --dry-run --debug 2>&1 | grep -E "hook-weight"
```

Expected output:
```
    helm.sh/hook-weight: "-5"  # ServiceAccount
    helm.sh/hook-weight: "-5"  # ConfigMap
    helm.sh/hook-weight: "-5"  # Role
    helm.sh/hook-weight: "-5"  # RoleBinding
    helm.sh/hook-weight: "0"   # Job
```

## Testing the Fix

```bash
# Uninstall previous attempt (if any)
helm uninstall kasm-agent -n kasm

# Clean up any leftover resources
kubectl delete job -l app.kubernetes.io/instance=kasm-agent -n kasm
kubectl delete secret -l config-type=cloudinit-final -n kasm

# Install with fixed chart
helm install kasm-agent ./kasm-agent-vm-chart --namespace kasm

# Watch the deployment
kubectl get job,pods -n kasm -w
```

## What to Expect

1. **ServiceAccount/Role/RoleBinding created** (hook weight -5)
2. **ConfigMap created** (hook weight -5)
3. **Job pod starts** (hook weight 0)
4. Job logs show:
   ```
   Reading manager token from secret...
   Manager token retrieved successfully (length: XX)
   Reading cloud-init template...
   Injecting manager token into cloud-init...
   Creating final cloud-init Secret...
   Cloud-init Secret created successfully
   ```
5. **VirtualMachine created** (regular resource)
6. **VM boots** and cloud-init runs

## Monitoring

```bash
# Check job status
kubectl get job -n kasm

# View job logs
kubectl logs -l job=token-injector -n kasm

# Check if Secret was created
kubectl get secret -l config-type=cloudinit-final -n kasm

# Watch VM creation
kubectl get vms,vmis -n kasm -w
```

## Hook Delete Policy

All hooks use `before-hook-creation` delete policy:
- On upgrade, old hook resources are deleted before new ones are created
- Prevents accumulation of old Job pods
- Ensures clean state for each deployment

## References

- [Helm Hooks Documentation](https://helm.sh/docs/topics/charts_hooks/)
- [Hook Weights](https://helm.sh/docs/topics/charts_hooks/#hook-weights)
