# Kasm Agent Cloud-Init Deployment

This directory contains cloud-init configuration files for automated deployment of Kasm Workspaces agent servers.

## Files

- `kasm-agent-cloud-init.yaml` - Template with placeholder variables
- `kasm-agent-cloud-init-example.yaml` - Example with inline configuration

## Prerequisites

Before deploying an agent server, you need:

1. **MANAGER_HOSTNAME** - The IP address, hostname, or FQDN of your Kasm Web App Server
   - Must be resolvable and reachable by the agent on port 443
   
2. **MANAGER_TOKEN** - The service registration token
   - Generated during the database/manager installation
   - Found in the Web App server's installation output
   
3. **AGENT_HOSTNAME** - The IP address, hostname, or FQDN of this agent server
   - Must be resolvable and reachable by the Web App Server
   - Can be auto-detected (default) or manually specified

## Usage

### Option 1: Using Environment Variables (Recommended for automation)

When deploying with cloud providers that support user-data environment variables:

```bash
# Set these in your cloud provider's user-data or metadata service
export MANAGER_HOSTNAME="kasm-manager.example.com"
export MANAGER_TOKEN="your-registration-token-here"
export AGENT_HOSTNAME="$(hostname -I | awk '{print $1}')"  # or specific IP
```

Then use `kasm-agent-cloud-init.yaml` as your user-data.

### Option 2: Inline Configuration

Edit `kasm-agent-cloud-init-example.yaml` and replace these values in the `runcmd` section:

```yaml
runcmd:
  - export MANAGER_HOSTNAME="your-manager-hostname"
  - export MANAGER_TOKEN="your-token-here"
  - export AGENT_HOSTNAME="$(hostname -I | awk '{print $1}')"
```

### Option 3: Cloud Provider Metadata

Most cloud providers allow passing variables via their metadata service. Example for AWS:

```bash
aws ec2 run-instances \
  --image-id ami-xxxxx \
  --instance-type t3.medium \
  --user-data file://kasm-agent-cloud-init.yaml \
  --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=kasm-agent-01}]"
```

## Deployment Examples

### AWS EC2

```bash
aws ec2 run-instances \
  --image-id ami-0c7217cdde317cfec \
  --instance-type t3.large \
  --key-name your-key-pair \
  --security-group-ids sg-xxxxx \
  --subnet-id subnet-xxxxx \
  --user-data file://kasm-agent-cloud-init-example.yaml
```

### OpenStack

```bash
openstack server create \
  --image ubuntu-22.04 \
  --flavor m1.large \
  --key-name your-key \
  --network your-network \
  --user-data kasm-agent-cloud-init-example.yaml \
  kasm-agent-01
```

### Azure

```bash
az vm create \
  --resource-group your-rg \
  --name kasm-agent-01 \
  --image Ubuntu2204 \
  --size Standard_D4s_v3 \
  --custom-data kasm-agent-cloud-init-example.yaml
```

### Google Cloud Platform

```bash
gcloud compute instances create kasm-agent-01 \
  --image-family=ubuntu-2204-lts \
  --image-project=ubuntu-os-cloud \
  --machine-type=n1-standard-4 \
  --metadata-from-file user-data=kasm-agent-cloud-init-example.yaml
```

## What the Cloud-Init Does

1. **Updates system packages** - Ensures the OS is up-to-date
2. **Downloads Kasm release** - Pulls version 1.17.0 from the official repository
3. **Verifies connectivity** - Checks if the manager is reachable on port 443
4. **Installs Kasm agent** - Runs the installation script with the agent role
5. **Logs everything** - All output is saved to `/var/log/kasm-agent-install.log`

## Post-Deployment Steps

After the cloud-init completes (typically 5-10 minutes):

1. Log into the Kasm administrative UI (https://your-manager-hostname)
2. Navigate to **Infrastructure > Docker Agents**
3. Locate the newly created agent
4. Click the menu arrow and select **Edit**
5. Ensure **Enabled** is selected
6. Click **Save**

## Verification

Check the installation logs on the agent server:

```bash
# Cloud-init status
cloud-init status

# Installation log
tail -f /var/log/kasm-agent-install.log

# Cloud-init output
tail -f /var/log/cloud-init-output.log
```

## Troubleshooting

### Agent not appearing in the UI

- Verify the agent can reach the manager: `curl -k https://$MANAGER_HOSTNAME:443`
- Check the registration token is correct
- Review logs: `/var/log/kasm-agent-install.log`

### Installation fails

- Check cloud-init logs: `journalctl -u cloud-init -f`
- Verify all three environment variables are set correctly
- Ensure the server meets minimum requirements (2 CPU, 4GB RAM minimum)

### Network connectivity issues

- Ensure security groups/firewall rules allow:
  - Agent → Manager: port 443 (HTTPS)
  - Manager → Agent: port 443 (HTTPS)
  - Users → Agent: ports for desktop sessions (typically 443)

## System Requirements

- **OS**: Ubuntu 22.04 LTS, Ubuntu 20.04 LTS, or compatible Linux distribution
- **CPU**: Minimum 2 cores (4+ recommended for production)
- **RAM**: Minimum 4GB (8GB+ recommended for production)
- **Disk**: Minimum 50GB
- **Network**: Connectivity to manager on port 443

## Version Information

- **Kasm Version**: 1.17.0.7f020d
- **Installation Method**: Standard online installation
- **Architecture**: AMD64 (x86-64)

For offline installations or ARM64 architecture, the cloud-init file will need to be modified to download additional image archives.

## References

- [Kasm Multi-Server Installation Guide](https://docs.kasm.com/docs/install/multi_server_install/index.html)
- [Installation Guide](https://kasm.com/docs/latest/install/multi_server_install/multi_installation_steps.html)
- [Architecture Roles](https://kasm.com/docs/latest/install/multi_server_install/multi_architecture_roles.html)
