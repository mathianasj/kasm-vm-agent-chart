# Kasm Agent VM Deployment Guide for OpenShift

This guide walks through deploying Kasm agent VMs on OpenShift Virtualization using the Helm chart.

## Current Cluster Status

Based on the inspection of your cluster:

- **Namespace**: `kasm`
- **Kasm Version**: 1.18.1
- **Manager Service**: `kasm-proxy-default:8443` and `kasm-manager-default:8181`
- **Manager Token Secret**: `kasm-secrets`
- **Route**: `kasm-route-kasm.apps.managed.sandbox2462.opentlc.com`

## Prerequisites Checklist

- [x] OpenShift Virtualization (KubeVirt) installed
- [x] Kasm Workspaces deployed in `kasm` namespace
- [x] Manager token available in `kasm-secrets` secret
- [ ] RHEL/CentOS image available for VMs
- [ ] Storage class available for VM disks

## Step 1: Prepare VM Image

You have several options for the VM image:

### Option A: Use OpenShift Virtualization OS Images (Recommended)

Check if RHEL images are available:

```bash
kubectl get pvc -n openshift-virtualization-os-images
```

If you have a RHEL 9 image, note its name and use it in values.yaml.

### Option B: Download RHEL Image

```bash
# Create a DataVolume for RHEL 9
cat <<EOF | kubectl apply -f -
apiVersion: cdi.kubevirt.io/v1beta1
kind: DataVolume
metadata:
  name: rhel9
  namespace: openshift-virtualization-os-images
spec:
  source:
    registry:
      url: "docker://registry.redhat.io/rhel9/rhel-guest-image:latest"
  pvc:
    accessModes:
      - ReadWriteOnce
    resources:
      requests:
        storage: 30Gi
EOF
```

## Step 2: Configure Values

Create a custom values file:

```bash
cat > kasm-agent-values.yaml <<EOF
kasm:
  manager:
    serviceName: "kasm-proxy-default"
    servicePort: 8443
  secretName: "kasm-secrets"
  tokenKey: "manager-token"
  version: "1.18.1"

vm:
  name: "kasm-agent"
  replicas: 1
  
  resources:
    cpu: 4
    memory: "8Gi"
  
  disk:
    size: "50Gi"
    storageClass: ""  # Use default
  
  image:
    pvc:
      enabled: true
      name: "rhel9"
      namespace: "openshift-virtualization-os-images"
    http:
      enabled: false
    registry:
      enabled: false
    containerDisk:
      enabled: false
  
  user:
    name: "cloud-user"
    sshAuthorizedKeys: []
  
  network:
    type: "masquerade"
EOF
```

## Step 3: Deploy the Chart

```bash
# From the kasm-openshift directory
helm install kasm-agent ./kasm-agent-vm-chart \
  --namespace kasm \
  --values kasm-agent-values.yaml
```

## Step 4: Monitor Deployment

Watch the deployment progress:

```bash
# Watch the token injector job
kubectl get job -n kasm -w

# Watch VM creation
kubectl get vms,vmis -n kasm -w

# Check VM status
kubectl get vmi kasm-agent-vm -n kasm -o wide
```

## Step 5: Verify Installation

### Check Cloud-Init Logs

Once the VM is running, check the installation logs:

```bash
# Get VM IP
VM_IP=$(kubectl get vmi kasm-agent-vm -n kasm -o jsonpath='{.status.interfaces[0].ipAddress}')
echo "VM IP: $VM_IP"

# Access the console
virtctl console kasm-agent-vm -n kasm

# Inside the VM, check logs:
sudo cat /var/log/kasm-agent-install.log
sudo cloud-init status --long
```

## Step 6: Enable Agent in Kasm

1. Access Kasm UI: https://kasm-route-kasm.apps.managed.sandbox2462.opentlc.com
2. Navigate to **Infrastructure** → **Docker Agents**
3. Find the new agent (it will show the VM's IP address)
4. Click the menu (⋮) → **Edit**
5. Check **Enabled**
6. Click **Save**

## Troubleshooting

### VM Not Starting

```bash
# Check VM events
kubectl describe vm kasm-agent-vm -n kasm

# Check DataVolume
kubectl get dv -n kasm
kubectl describe dv kasm-agent-vm-rootdisk -n kasm

# Check storage
kubectl get pvc -n kasm
```

### Token Injector Job Failed

```bash
# Check job logs
kubectl logs job/kasm-agent-kasm-agent-vm-token-injector -n kasm

# Verify secret exists
kubectl get secret kasm-secrets -n kasm
kubectl get secret kasm-secrets -n kasm -o jsonpath='{.data.manager-token}' | base64 -d | wc -c
```

### Agent Installation Failed

```bash
# Access VM console
virtctl console kasm-agent-vm -n kasm

# Check installation log
sudo tail -f /var/log/kasm-agent-install.log

# Test connectivity to manager
curl -k https://kasm-proxy-default.kasm.svc.cluster.local:8443

# Check DNS resolution
nslookup kasm-proxy-default.kasm.svc.cluster.local
```

## Scaling Up

To deploy multiple agents:

```bash
# Update values
helm upgrade kasm-agent ./kasm-agent-vm-chart \
  --namespace kasm \
  --set vm.replicas=3 \
  --values kasm-agent-values.yaml
```

This will create:
- `kasm-agent-0`
- `kasm-agent-1`
- `kasm-agent-2`

## Cleanup

To remove all agent VMs:

```bash
# Uninstall the release
helm uninstall kasm-agent -n kasm

# Clean up PVCs if needed
kubectl delete pvc -l app.kubernetes.io/instance=kasm-agent -n kasm

# Clean up secrets created by the job
kubectl delete secret kasm-agent-vm-cloudinit-final -n kasm
```

## Next Steps

1. **Test workspaces**: Create a test workspace and ensure it launches on the new agent
2. **Configure zones**: In Kasm, organize agents into zones if needed
3. **Monitor resources**: Watch CPU/memory usage and scale as needed
4. **Set up backups**: Configure VM snapshots if needed

## Architecture Diagram

```
┌────────────────────────────────────────────────────────┐
│ OpenShift Cluster - kasm namespace                     │
│                                                         │
│  ┌──────────────────────────────────────────────────┐  │
│  │ Kasm Control Plane (Kubernetes)                  │  │
│  │  - kasm-db (PostgreSQL)                          │  │
│  │  - kasm-api                                       │  │
│  │  - kasm-manager-default                           │  │
│  │  - kasm-proxy-default ←──┐                        │  │
│  └──────────────────────────│───────────────────────┘  │
│                              │                          │
│  ┌───────────────────────────┼────────────────────┐    │
│  │ Agent VMs (KubeVirt)      │                    │    │
│  │  ┌────────────────────────┼──────────┐         │    │
│  │  │ kasm-agent-0           │          │         │    │
│  │  │  RHEL 9 + Docker       │          │         │    │
│  │  │  Kasm Agent 1.18.1 ────┘          │         │    │
│  │  └────────────────────────────────────┘         │    │
│  │  ┌───────────────────────────────────┐          │    │
│  │  │ kasm-agent-1                      │          │    │
│  │  │  RHEL 9 + Docker                  │          │    │
│  │  │  Kasm Agent 1.18.1 ───────────────┼──┐       │    │
│  │  └───────────────────────────────────┘  │       │    │
│  └─────────────────────────────────────────┼───────┘    │
│                                            │            │
│  ┌─────────────────────────────────────────┼─────────┐  │
│  │ User Workspaces (Docker containers)     │         │  │
│  │  Running inside agent VMs               │         │  │
│  └─────────────────────────────────────────┼─────────┘  │
│                                            │            │
└────────────────────────────────────────────┼────────────┘
                                             │
                                             │
                                  ┌──────────┴─────────┐
                                  │ External Users     │
                                  │ via OpenShift Route│
                                  └────────────────────┘
```

## Benefits of This Approach

1. **Fully Automated**: Cloud-init handles complete agent setup
2. **Dynamic Discovery**: Services discovered via Kubernetes DNS
3. **Secure**: Token managed via Kubernetes Secrets
4. **Scalable**: Easy to deploy multiple agents with replicas
5. **GitOps Ready**: Can be managed via ArgoCD or Flux
6. **OpenShift Native**: Uses KubeVirt and standard Kubernetes resources

## Support

For issues or questions:
- Check the chart README: `kasm-agent-vm-chart/README.md`
- Review Kasm documentation: https://docs.kasm.com
- Check KubeVirt docs: https://kubevirt.io
