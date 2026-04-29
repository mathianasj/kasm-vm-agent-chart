# Using DataSources with Kasm Agent VMs

## What are DataSources?

DataSources are OpenShift Virtualization resources that provide references to boot source images (OS templates). They are managed by the OpenShift Virtualization operator and provide:

- **Automatic updates**: Boot sources are kept up-to-date
- **Namespace isolation**: Images stored centrally, referenced across namespaces
- **Simplified configuration**: Just reference the DataSource name
- **Best practice**: Recommended by Red Hat for OpenShift Virtualization

## Available DataSources

Check what DataSources are available in your cluster:

```bash
kubectl get datasources -n openshift-virtualization-os-images
```

Example output:
```
NAME              AGE
centos-stream10   18h
centos-stream9    18h
fedora            18h
rhel10            18h
rhel7             18h
rhel8             18h
rhel9             18h
win10             18h
win11             18h
```

## Using DataSources in the Helm Chart

### Default Configuration (RHEL 9)

The chart is pre-configured to use the `rhel9` DataSource:

```yaml
vm:
  image:
    dataSource:
      enabled: true
      kind: "DataSource"
      name: "rhel9"
      namespace: "openshift-virtualization-os-images"
```

### Using a Different DataSource

To use a different OS (e.g., CentOS Stream 9):

```yaml
vm:
  image:
    dataSource:
      enabled: true
      kind: "DataSource"
      name: "centos-stream9"
      namespace: "openshift-virtualization-os-images"
```

### Install Command

```bash
helm install kasm-agent ./kasm-agent-vm-chart \
  --namespace kasm \
  --set vm.image.dataSource.name=rhel9
```

## How It Works

When you specify a DataSource, the DataVolumeTemplate uses `sourceRef`:

```yaml
dataVolumeTemplates:
  - metadata:
      name: kasm-agent-vm-rootdisk
    spec:
      sourceRef:
        kind: DataSource
        name: rhel9
        namespace: openshift-virtualization-os-images
      pvc:
        accessModes:
        - ReadWriteOnce
        resources:
          requests:
            storage: 50Gi
```

This creates a new PVC by cloning the boot source PVC referenced by the DataSource.

## Inspecting a DataSource

```bash
kubectl get datasource rhel9 -n openshift-virtualization-os-images -o yaml
```

Key fields:
- `spec.source.pvc`: The source PVC containing the OS image
- `metadata.labels.instancetype.kubevirt.io/default-instancetype`: Recommended VM size
- `metadata.labels.instancetype.kubevirt.io/default-preference`: OS-specific settings

## Fallback Options

If DataSources are not available, the chart supports fallback options:

### Option 1: Direct PVC Reference

```yaml
vm:
  image:
    dataSource:
      enabled: false
    pvc:
      enabled: true
      name: "my-rhel9-pvc"
      namespace: "openshift-virtualization-os-images"
```

### Option 2: HTTP URL

```yaml
vm:
  image:
    dataSource:
      enabled: false
    http:
      enabled: true
      url: "https://example.com/rhel9.qcow2"
```

### Option 3: Container Registry

```yaml
vm:
  image:
    dataSource:
      enabled: false
    registry:
      enabled: true
      url: "docker://quay.io/containerdisks/rhel:9"
      pullMethod: "node"
```

## Verifying DataSource Reference

After deploying, check the DataVolume was created correctly:

```bash
# List DataVolumes
kubectl get datavolumes -n kasm

# Check DataVolume details
kubectl describe datavolume kasm-agent-vm-rootdisk -n kasm
```

Look for:
```yaml
Source:
  Source Ref:
    Kind:       DataSource
    Name:       rhel9
    Namespace:  openshift-virtualization-os-images
```

## Troubleshooting

### DataSource Not Found

```bash
# Check if DataSource exists
kubectl get datasource rhel9 -n openshift-virtualization-os-images

# If not found, check available DataSources
kubectl get datasources -n openshift-virtualization-os-images

# Update your values.yaml with an available DataSource name
```

### Cross-Namespace Access Issues

DataSources can be referenced across namespaces by default in OpenShift Virtualization. If you encounter issues:

```bash
# Check if the DataSource has the correct status
kubectl get datasource rhel9 -n openshift-virtualization-os-images -o jsonpath='{.status.conditions}'

# Ensure CDI is running
kubectl get pods -n openshift-cnv | grep cdi
```

### PVC Not Creating

```bash
# Check DataVolume events
kubectl describe datavolume kasm-agent-vm-rootdisk -n kasm

# Check CDI controller logs
kubectl logs -n openshift-cnv -l app=containerized-data-importer
```

## Benefits Over Other Methods

| Method | Pros | Cons |
|--------|------|------|
| **DataSource** | ✅ Managed by OpenShift<br>✅ Auto-updates<br>✅ Best practice<br>✅ Simple config | ❌ Requires OpenShift Virt operator |
| PVC | ✅ Direct control<br>✅ Custom images | ❌ Manual updates<br>❌ More config |
| HTTP | ✅ External sources | ❌ Slower<br>❌ Network dependent<br>❌ No caching |
| Registry | ✅ Container-native | ❌ Not ideal for VMs<br>❌ Performance overhead |

## Recommendation

**Always use DataSources when available on OpenShift Virtualization.** They provide the best integration with the platform and require minimal configuration.

## Example Deployment

Complete example using rhel9 DataSource:

```bash
cat > kasm-agent-datasource.yaml <<EOF
kasm:
  manager:
    serviceName: "kasm-proxy-default"
    servicePort: 8443
  secretName: "kasm-secrets"
  tokenKey: "manager-token"
  version: "1.18.1"

vm:
  name: "kasm-agent"
  replicas: 2
  
  resources:
    cpu: 4
    memory: "8Gi"
  
  disk:
    size: "50Gi"
  
  image:
    dataSource:
      enabled: true
      kind: "DataSource"
      name: "rhel9"
      namespace: "openshift-virtualization-os-images"
  
  network:
    type: "masquerade"
EOF

helm install kasm-agent ./kasm-agent-vm-chart \
  --namespace kasm \
  --values kasm-agent-datasource.yaml
```

This will create 2 RHEL 9 VMs (`kasm-agent-0` and `kasm-agent-1`) using the managed rhel9 DataSource.
