# Kasm Agent VM Helm Chart

This Helm chart deploys Kasm Workspaces Agent VMs on OpenShift Virtualization (KubeVirt).

## Features

- ✅ **Automated agent deployment** on OpenShift Virtualization VMs
- ✅ **Automatic service discovery** - Finds Kasm manager service in the same namespace
- ✅ **Secure token injection** - Retrieves manager token from Kubernetes secrets
- ✅ **Auto-detected agent hostname** - Uses VM's assigned IP address
- ✅ **Multi-agent support** - Deploy multiple agent VMs with replicas
- ✅ **Cloud-init automation** - Complete hands-off installation

## Prerequisites

1. **OpenShift Virtualization** (KubeVirt) installed and running
2. **Kasm Workspaces** deployed in the cluster (typically in `kasm` namespace)
3. **Storage** - A StorageClass that supports ReadWriteOnce PVCs
4. **RHEL/CentOS image** - Available as PVC, HTTP URL, or container image
5. **Network** - VMs must be able to reach the Kasm manager service

## Quick Start

### 1. Install in the same namespace as Kasm

```bash
helm install kasm-agent ./kasm-agent-vm-chart \
  --namespace kasm \
  --set vm.name=kasm-agent-01
```

### 2. Install with custom configuration

```bash
helm install kasm-agent ./kasm-agent-vm-chart \
  --namespace kasm \
  --set vm.name=kasm-agent-01 \
  --set vm.replicas=3 \
  --set vm.resources.cpu=8 \
  --set vm.resources.memory=16Gi \
  --set vm.disk.size=100Gi
```

### 3. Install using a values file

```bash
helm install kasm-agent ./kasm-agent-vm-chart \
  --namespace kasm \
  --values custom-values.yaml
```

## Configuration

### Kasm Configuration

| Parameter | Description | Default |
|-----------|-------------|---------|
| `kasm.manager.serviceName` | Kasm manager/proxy service name | `kasm-proxy-default` |
| `kasm.manager.servicePort` | Kasm manager service port | `8443` |
| `kasm.secretName` | Secret containing manager token | `kasm-secrets` |
| `kasm.tokenKey` | Key in secret for manager token | `manager-token` |
| `kasm.version` | Kasm version to install | `1.18.1` |

### VM Configuration

| Parameter | Description | Default |
|-----------|-------------|---------|
| `vm.name` | VM name | `kasm-agent-vm` |
| `vm.replicas` | Number of agent VMs | `1` |
| `vm.resources.cpu` | CPU cores | `4` |
| `vm.resources.memory` | Memory | `8Gi` |
| `vm.disk.size` | Root disk size | `50Gi` |
| `vm.disk.storageClass` | Storage class | `""` (default) |

### Image Configuration

Choose one of the following image sources:

#### Option 1: PVC (Recommended for production)

```yaml
vm:
  image:
    pvc:
      enabled: true
      name: "rhel9-base"
      namespace: "openshift-virtualization-os-images"
```

#### Option 2: HTTP URL

```yaml
vm:
  image:
    http:
      enabled: true
      url: "https://your-server.com/rhel9.qcow2"
```

#### Option 3: Container Registry

```yaml
vm:
  image:
    registry:
      enabled: true
      url: "docker://quay.io/your-org/rhel9:latest"
      pullMethod: "node"  # or "pod"
```

#### Option 4: Container Disk

```yaml
vm:
  image:
    containerDisk:
      enabled: true
      image: "quay.io/containerdisks/rhel:9"
```

### Network Configuration

```yaml
vm:
  network:
    # Use pod networking (NAT)
    type: "masquerade"

    # OR use bridge networking
    # type: "bridge"
    # networkAttachmentDefinition: "kasm-network"
```

### User Configuration

```yaml
vm:
  user:
    name: "cloud-user"
    sshAuthorizedKeys:
      - "ssh-rsa AAAA... your-key"
```

## How It Works

### 1. Pre-Install Hook

A Kubernetes Job runs before VM creation:

1. Reads the manager token from the `kasm-secrets` Secret
2. Reads the cloud-init template from the ConfigMap
3. Injects the token into the cloud-init configuration
4. Creates a final Secret with the complete cloud-init data

### 2. VM Creation

The VirtualMachine resource is created with:

- Cloud-init data from the injected Secret
- Auto-detected agent hostname (VM's IP address)
- Manager hostname from the Kasm service DNS name
- Specified resources and disk size

### 3. Agent Installation

On first boot, the VM:

1. Runs cloud-init with the embedded installation script
2. Downloads the Kasm agent installer
3. Installs the agent with auto-configured settings
4. Connects to the Kasm manager service

### 4. Manager Configuration

After installation, enable the agent in Kasm:

1. Log into Kasm admin UI
2. Navigate to **Infrastructure > Docker Agents**
3. Find the new agent (by IP address)
4. Enable it and save

## Architecture

```
┌─────────────────────────────────────────────────────┐
│ Kasm Namespace                                      │
│                                                     │
│  ┌──────────────┐         ┌─────────────────┐      │
│  │ kasm-secrets │────────>│ Token Injector  │      │
│  │              │         │ Job             │      │
│  └──────────────┘         └────────┬────────┘      │
│                                    │               │
│                                    v               │
│  ┌──────────────────────────────────────────┐      │
│  │ kasm-agent-vm-cloudinit-final (Secret)   │      │
│  └───────────────────┬──────────────────────┘      │
│                      │                             │
│                      v                             │
│  ┌─────────────────────────────────┐               │
│  │ Kasm Agent VM (VirtualMachine)  │               │
│  │  ┌───────────────────────────┐  │               │
│  │  │ RHEL 9                    │  │               │
│  │  │ + Cloud-init              │  │               │
│  │  │ + Kasm Agent 1.18.1       │──┼───┐          │
│  │  └───────────────────────────┘  │   │          │
│  └─────────────────────────────────┘   │          │
│                                        │          │
│  ┌──────────────────────┐              │          │
│  │ kasm-proxy-default   │<─────────────┘          │
│  │ kasm-manager-default │                         │
│  └──────────────────────┘                         │
│                                                    │
└────────────────────────────────────────────────────┘
```

## Advanced Usage

### Deploy Multiple Agents

```yaml
vm:
  name: kasm-agent
  replicas: 5  # Creates kasm-agent-0 through kasm-agent-4
```

### Use Different Kasm Manager

If your Kasm manager is in a different namespace or external:

```yaml
kasm:
  manager:
    # For same cluster, different namespace
    serviceName: "kasm-proxy"
    servicePort: 8443

    # For external manager
    externalHostname: "kasm.example.com:443"
```

### Custom Node Placement

```yaml
nodeSelector:
  node-role.kubernetes.io/worker: ""
  kubernetes.io/hostname: "worker-03"

tolerations:
  - key: "dedicated"
    operator: "Equal"
    value: "kasm-agents"
    effect: "NoSchedule"

affinity:
  podAntiAffinity:
    preferredDuringSchedulingIgnoredDuringExecution:
    - weight: 100
      podAffinityTerm:
        labelSelector:
          matchLabels:
            app.kubernetes.io/component: kasm-agent
        topologyKey: kubernetes.io/hostname
```

### Custom Storage Class

```yaml
vm:
  disk:
    size: "100Gi"
    storageClass: "ocs-storagecluster-ceph-rbd"
```

## Troubleshooting

### Check VM Status

```bash
# List VMs
kubectl get vms -n kasm

# Get VM details
kubectl describe vm kasm-agent-vm -n kasm

# Check if VM is running
kubectl get vmi -n kasm
```

### View Installation Logs

```bash
# SSH into the VM (if SSH key was configured)
ssh cloud-user@<vm-ip>

# View cloud-init logs
sudo cat /var/log/cloud-init-output.log
sudo cat /var/log/kasm-agent-install.log

# Check cloud-init status
cloud-init status --long
```

### Access VM Console

```bash
# Using virtctl
virtctl console kasm-agent-vm -n kasm

# Or use OpenShift Console
# Navigate to: Virtualization > VirtualMachines > kasm-agent-vm > Console
```

### Common Issues

#### VM Won't Start

- Check if the image source is accessible
- Verify storage class exists and has capacity
- Check node has enough resources

```bash
kubectl get pvc -n kasm
kubectl describe vm kasm-agent-vm -n kasm
```

#### Agent Not Appearing in Kasm UI

- Verify VM can reach the manager service
- Check installation logs
- Verify manager token is correct

```bash
# From within the VM
curl -k https://kasm-proxy-default.kasm.svc.cluster.local:8443
```

#### Token Injector Job Failed

- Check if secret exists
- Verify RBAC permissions

```bash
kubectl get job -n kasm
kubectl logs job/kasm-agent-vm-token-injector -n kasm
kubectl get secret kasm-secrets -n kasm -o jsonpath='{.data.manager-token}' | base64 -d
```

## Upgrading

### Upgrade the Chart

```bash
helm upgrade kasm-agent ./kasm-agent-vm-chart \
  --namespace kasm \
  --values custom-values.yaml
```

### Upgrade Kasm Version

```bash
helm upgrade kasm-agent ./kasm-agent-vm-chart \
  --namespace kasm \
  --set kasm.version=1.19.0
```

Note: This will recreate the VMs with the new version.

## Uninstalling

```bash
# Delete the Helm release
helm uninstall kasm-agent -n kasm

# Manually clean up PVCs if needed
kubectl delete pvc -l app.kubernetes.io/instance=kasm-agent -n kasm
```

## Security Considerations

1. **Secret Management**: The manager token is read from a Kubernetes Secret
2. **RBAC**: Minimal permissions are granted to the token-injector Job
3. **Network Isolation**: VMs run in the same namespace as Kasm for network policies
4. **SSH Access**: Optional - configure SSH keys only if needed for troubleshooting

## Requirements

- **OpenShift**: 4.12+ with OpenShift Virtualization
- **KubeVirt**: v0.59+
- **Kasm**: 1.17.0+ (tested with 1.18.1)
- **Storage**: StorageClass supporting RWO with 50GB+ per agent
- **Memory**: 8GB+ RAM per agent VM
- **CPU**: 4+ cores per agent VM

## Contributing

Found an issue or have a suggestion? Please file an issue or submit a pull request.

## License

This Helm chart is provided as-is for use with Kasm Workspaces deployments.
