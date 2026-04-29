# Kasm on OpenShift

[![Release Charts](https://github.com/mathianasj/kasm-openshift/actions/workflows/release-chart.yaml/badge.svg)](https://github.com/mathianasj/kasm-openshift/actions/workflows/release-chart.yaml)

This repository contains automation for deploying Kasm Workspaces agents on OpenShift Virtualization.

## Installation

### Add Helm Repository

```bash
helm repo add kasm-openshift https://mathianasj.github.io/kasm-openshift/
helm repo update
```

### Install the Chart

```bash
helm install kasm-agent kasm-openshift/kasm-agent-vm \
  --namespace kasm \
  --create-namespace
```

### Install with Custom Values

```bash
# Create custom values
cat > my-values.yaml <<EOF
vm:
  name: "kasm-agent"
  replicas: 3
  resources:
    cpu: 8
    memory: "16Gi"
  disk:
    size: "100Gi"
EOF

# Install
helm install kasm-agent kasm-openshift/kasm-agent-vm \
  --namespace kasm \
  --values my-values.yaml
```

## What's Included

### 1. Helm Chart (Recommended Approach)

The `kasm-agent-vm-chart/` provides:

- **Automatic service discovery** via Kubernetes DNS
- **Secure token injection** from Kubernetes Secrets
- **Support for multiple agent VMs** with replicas
- **Full cloud-init automation**
- **DataSource support** for OpenShift Virtualization boot sources

**Use case**: Production deployments on OpenShift Virtualization

### 2. Cloud-Init Files (Simple Approach)

Located in the root directory:

- `kasm-agent-cloud-init.yaml` - Template with environment variables
- `kasm-agent-cloud-init-example.yaml` - Example with inline configuration
- `KASM-AGENT-README.md` - Documentation for cloud-init approach

**Use case**: Manual VM creation or simple automation

## Quick Start

### Using the Helm Chart from this Repository (Recommended)

```bash
# 1. Add the Helm repository
helm repo add kasm-openshift https://mathianasj.github.io/kasm-openshift/
helm repo update

# 2. Install the chart
helm install kasm-agent kasm-openshift/kasm-agent-vm \
  --namespace kasm \
  --set vm.replicas=3 \
  --set vm.resources.cpu=8 \
  --set vm.resources.memory=16Gi

# 3. Watch deployment
kubectl get vms,vmis -n kasm -w

# 4. Enable agent in Kasm UI
# Infrastructure → Docker Agents → Enable the new agent
```

### Using from Local Clone

```bash
# 1. Clone the repository
git clone https://github.com/mathianasj/kasm-openshift.git
cd kasm-openshift

# 2. Review and customize values
cp kasm-agent-vm-chart/values-example.yaml my-values.yaml
vim my-values.yaml

# 3. Install the chart
helm install kasm-agent ./kasm-agent-vm-chart \
  --namespace kasm \
  --values my-values.yaml

# 4. Watch deployment
kubectl get vms,vmis -n kasm -w
```

## How It Works

### Helm Chart Architecture

```
┌─────────────────────────────────────────────────────┐
│ 1. Helm Install                                     │
│    ├─ ServiceAccount + RBAC                         │
│    ├─ Cloud-init Template ConfigMap                 │
│    └─ Token Injector Job (pre-install hook)         │
│       ├─ Reads manager-token from kasm-secrets      │
│       ├─ Injects token into cloud-init              │
│       └─ Creates final cloud-init Secret            │
└─────────────────┬───────────────────────────────────┘
                  │
                  ▼
┌─────────────────────────────────────────────────────┐
│ 2. VirtualMachine Creation                          │
│    ├─ DataVolume (RHEL image via DataSource)        │
│    ├─ Cloud-init from Secret                        │
│    └─ Auto-configured networking                    │
└─────────────────┬───────────────────────────────────┘
                  │
                  ▼
┌─────────────────────────────────────────────────────┐
│ 3. VM Boot & Cloud-Init                             │
│    ├─ Download Kasm agent installer                 │
│    ├─ Auto-detect agent IP (AGENT_HOSTNAME)         │
│    ├─ Use service DNS (MANAGER_HOSTNAME)            │
│    ├─ Install agent with injected token             │
│    └─ Register with Kasm manager                    │
└─────────────────┬───────────────────────────────────┘
                  │
                  ▼
┌─────────────────────────────────────────────────────┐
│ 4. Manual Step: Enable in Kasm UI                   │
│    Infrastructure → Docker Agents → Enable          │
└─────────────────────────────────────────────────────┘
```

## Key Features

### ✅ Automated Discovery

- **Manager Hostname**: Auto-discovered via Kubernetes service DNS
  - Example: `kasm-proxy-default.kasm.svc.cluster.local:8443`
- **Agent Hostname**: Auto-detected from VM's assigned IP address
- **Manager Token**: Securely retrieved from Kubernetes Secret

### ✅ Kubernetes-Native

- Deployed via Helm chart
- Uses KubeVirt VirtualMachines
- Secrets management via Kubernetes
- RBAC for least-privilege access
- Supports GitOps workflows

### ✅ Production Ready

- Multi-agent support with replicas
- Customizable resources (CPU, memory, disk)
- Node placement controls (nodeSelector, affinity, tolerations)
- Multiple image sources (DataSource, PVC, HTTP, registry, containerDisk)
- Network options (masquerade NAT or bridge)

## Repository Structure

```
kasm-openshift/
├── README.md                          # This file
├── DEPLOYMENT-GUIDE.md                 # Step-by-step deployment guide
│
├── kasm-agent-cloud-init.yaml          # Simple cloud-init template
├── kasm-agent-cloud-init-example.yaml  # Cloud-init example
├── KASM-AGENT-README.md                # Cloud-init documentation
│
└── kasm-agent-vm-chart/                # Helm chart (recommended)
    ├── Chart.yaml                      # Chart metadata
    ├── values.yaml                     # Default configuration
    ├── values-example.yaml             # Example configuration
    ├── README.md                       # Chart documentation
    ├── DATASOURCE-GUIDE.md             # DataSource usage guide
    ├── .helmignore                     # Files to ignore in package
    └── templates/
        ├── _helpers.tpl                # Template helpers
        ├── serviceaccount.yaml         # RBAC for token injection
        ├── cloudinit-configmap.yaml    # Cloud-init template
        ├── token-injector-job.yaml     # Pre-install job
        ├── virtualmachine.yaml         # VM definition
        └── NOTES.txt                   # Post-install instructions
```

## Prerequisites

- **OpenShift**: 4.12+ with OpenShift Virtualization
- **Kasm Workspaces**: Deployed in a namespace (e.g., `kasm`)
- **Storage**: StorageClass with 50GB+ capacity per agent
- **VM Image**: RHEL 9 or compatible Linux image (via DataSource)
- **Access**: Cluster admin or namespace admin permissions

## Documentation

- [Deployment Guide](DEPLOYMENT-GUIDE.md) - Complete step-by-step guide
- [Helm Chart README](kasm-agent-vm-chart/README.md) - Chart documentation
- [DataSource Guide](kasm-agent-vm-chart/DATASOURCE-GUIDE.md) - Using DataSources
- [Cloud-Init README](KASM-AGENT-README.md) - Manual cloud-init approach
- [Kasm Multi-Server Docs](https://docs.kasm.com/docs/install/multi_server_install/)

## Configuration Options

### Kasm Settings

| Setting | Description | Default |
|---------|-------------|---------|
| `kasm.manager.serviceName` | Kasm manager service | `kasm-proxy-default` |
| `kasm.manager.servicePort` | Manager service port | `8443` |
| `kasm.secretName` | Secret with manager token | `kasm-secrets` |
| `kasm.tokenKey` | Token key in secret | `manager-token` |
| `kasm.version` | Kasm version to install | `1.18.1` |

### VM Settings

| Setting | Description | Default |
|---------|-------------|---------|
| `vm.name` | VM name prefix | `kasm-agent-vm` |
| `vm.replicas` | Number of agents | `1` |
| `vm.resources.cpu` | CPU cores | `4` |
| `vm.resources.memory` | Memory | `8Gi` |
| `vm.disk.size` | Disk size | `50Gi` |

### Image Sources

The chart supports multiple image sources (choose one):

| Source | Setting | Recommended |
|--------|---------|-------------|
| **DataSource** | `vm.image.dataSource.enabled=true` | ✅ **Best for OpenShift** |
| PVC | `vm.image.pvc.enabled=true` | For custom images |
| HTTP | `vm.image.http.enabled=true` | For external sources |
| Registry | `vm.image.registry.enabled=true` | For container images |

## Examples

### Deploy Single Agent

```bash
helm install kasm-agent kasm-openshift/kasm-agent-vm \
  --namespace kasm \
  --set vm.name=kasm-agent-01
```

### Deploy Multiple Agents (Scale Out)

```bash
helm install kasm-agent kasm-openshift/kasm-agent-vm \
  --namespace kasm \
  --set vm.replicas=5 \
  --set vm.resources.cpu=8 \
  --set vm.resources.memory=16Gi
```

### Use Different OS (CentOS Stream 9)

```bash
helm install kasm-agent kasm-openshift/kasm-agent-vm \
  --namespace kasm \
  --set vm.image.dataSource.name=centos-stream9
```

### Deploy with SSH Access

```bash
helm install kasm-agent kasm-openshift/kasm-agent-vm \
  --namespace kasm \
  --set-string 'vm.user.sshAuthorizedKeys[0]=ssh-rsa AAAA...'
```

### Use External Kasm Manager

```bash
helm install kasm-agent kasm-openshift/kasm-agent-vm \
  --namespace kasm \
  --set kasm.manager.externalHostname=kasm.example.com:443
```

## Troubleshooting

### Check Deployment Status

```bash
# VM status
kubectl get vms,vmis -n kasm

# Job status
kubectl get jobs -n kasm

# Logs
kubectl logs job/kasm-agent-kasm-agent-vm-token-injector -n kasm
```

### Access VM Console

```bash
# Using virtctl
virtctl console kasm-agent-vm -n kasm

# View installation logs (inside VM)
sudo cat /var/log/kasm-agent-install.log
```

### Common Issues

1. **VM won't start**: Check DataVolume and storage
   ```bash
   kubectl get datavolumes -n kasm
   kubectl describe vm kasm-agent-vm -n kasm
   ```

2. **Agent not in Kasm UI**: Check network connectivity and logs
   ```bash
   virtctl console kasm-agent-vm -n kasm
   # Inside VM:
   curl -k https://kasm-proxy-default.kasm.svc.cluster.local:8443
   ```

3. **Token injector failed**: Verify secret exists and RBAC permissions
   ```bash
   kubectl get secret kasm-secrets -n kasm
   kubectl logs job/kasm-agent-kasm-agent-vm-token-injector -n kasm
   ```

See [DEPLOYMENT-GUIDE.md](DEPLOYMENT-GUIDE.md) for detailed troubleshooting.

## Upgrading

### Upgrade the Chart

```bash
# Update repository
helm repo update

# Upgrade
helm upgrade kasm-agent kasm-openshift/kasm-agent-vm \
  --namespace kasm \
  --reuse-values
```

### Change Kasm Version

```bash
helm upgrade kasm-agent kasm-openshift/kasm-agent-vm \
  --namespace kasm \
  --set kasm.version=1.19.0
```

### Scale Agents

```bash
helm upgrade kasm-agent kasm-openshift/kasm-agent-vm \
  --namespace kasm \
  --set vm.replicas=10
```

## Uninstalling

```bash
# Uninstall the release
helm uninstall kasm-agent -n kasm

# Clean up PVCs if needed
kubectl delete pvc -l app.kubernetes.io/instance=kasm-agent -n kasm
```

## Contributing

Contributions welcome! Please:

1. Fork the repository
2. Create a feature branch
3. Test changes thoroughly
4. Submit a pull request

## CI/CD

This repository uses GitHub Actions to automatically:
- Lint Helm charts on pull requests
- Package and release charts on merges to master
- Publish to GitHub Pages for Helm repository hosting

## License

This project is provided as-is for use with Kasm Workspaces deployments on OpenShift.

## Support

- **Issues**: https://github.com/mathianasj/kasm-openshift/issues
- **Discussions**: https://github.com/mathianasj/kasm-openshift/discussions

## Related Resources

- [Kasm Documentation](https://docs.kasm.com/)
- [OpenShift Virtualization](https://docs.openshift.com/container-platform/latest/virt/about_virt/about-virt.html)
- [KubeVirt](https://kubevirt.io/)
- [Helm Charts](https://helm.sh/)
