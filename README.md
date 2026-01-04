# Deploying Boomi CAM LE 6.2 on AWS EKS in Tethered Mode

**Target QPS**: 1500 sustained | **Deployment Mode**: Tethered (connects to Boomi Cloud)

This guide covers deploying Boomi Cloud API Management Local Edition 6.2 in tethered mode on AWS EKS for 1500 QPS capacity with hybrid SaaS+LE API deployment.

## Quick Start

### Complete Deployment Steps

**Total Time**: 90-140 minutes

#### Step 1: Obtain Boomi Cloud Credentials

Before deployment, get these from Boomi Control Center:

1. **API Credentials**
   - Navigate to: Control Center → Settings → API Credentials → Create New
   - Save: API Key and API Secret

2. **Area ID**
   - Navigate to: Control Center → Settings → Area Management
   - Note: Your Cloud Area ID

#### Step 2: Configure Deployment

```bash
cd cam-le-th-aws-eks-deployment

# Copy template
cp config/my-config.env.template config/my-config.env

# Edit configuration
vi config/my-config.env
```

**Update these required values**:
- `CAM_SAAS_API_KEY` - Your Boomi Cloud API key
- `CAM_SAAS_API_SECRET` - Your Boomi Cloud API secret  
- `CAM_SAAS_AREA_ID` - Your Boomi Cloud area ID
- `CAM_DB_PASSWORD` - Database admin password (strong password required)
- `CAM_DML_PASSWORD` - Database DML user password
- `CAM_ADMIN_PASSWORD` - CAM LE admin password
- `CAM_AWS_REGION` - AWS region (default: ap-southeast-2)

#### Step 3: Source Configuration

```bash
source config/my-config.env
```

#### Step 4: Deploy Base Infrastructure (75-120 minutes)

```bash
# Deploy EKS cluster, Aurora DB, and base CAM LE components
./scripts/deploy-cam-le-untethered-complete.sh --interactive
```

This creates:
- EKS cluster with 4 m5.xlarge nodes
- Aurora MySQL db.r6g.2xlarge (Multi-AZ)
- 6 Traffic Manager replicas (1500 QPS capacity)
- Platform API, Config UI, Cache, Loader components

#### Step 5: Enable Tethered Mode Features (5-10 minutes)

```bash
# Add Log Collector and Boomi Cloud connectivity
./scripts/enable-tethered-mode.sh
```

This adds:
- Log Collector (2 replicas with 5Gi storage)
- Boomi Cloud credential secrets
- Cloud sync configuration (every 15 minutes)

#### Step 6: Validate Deployment

```bash
# Check all pods running (should see 13 total pods)
kubectl get pods -n camle

# Verify Traffic Manager (should see 6 pods)
kubectl get pods -n camle | grep trafficmanager

# Verify Log Collector (should see 2 pods)
kubectl get pods -n camle | grep logcollector

# Check Cloud API sync
kubectl logs -l app=loader -n camle | grep "Cloud sync"

# Check Log Collector uploading
kubectl logs logcollector-0 -n camle -c logsync
```

#### Step 7: Test API Sync (Optional)

1. Create a test API in Boomi Cloud Control Center
2. Set deployment target: "Local Edition"
3. Wait 15 minutes for automatic sync
4. Verify: `kubectl logs -l app=loader -n camle | grep "Synced API"`

### Access Points

After deployment completes:

```bash
# Get Traffic Manager URL
kubectl get svc trafficmanager-svc -n camle

# Get Config UI URL  
kubectl get svc configui-svc -n camle

# Get Platform API URL (internal only)
kubectl get svc platformapi-svc -n camle
```

## Tethered Mode Differences

### What's Different from Untethered Mode?

| Feature | Untet

hered | Tethered (This Deployment) |
|---------|-----------|---------------------------|
| **API Configuration** | Local Config UI | Boomi Cloud Control Center |
| **Log Collector** | Disabled | **Enabled** (sends to Boomi Cloud) |
| **API Sync** | Not applicable | Every 15 minutes from Cloud |
| **Hybrid Deployment** | Not supported | **Supported** (SaaS + LE APIs) |
| **Reporting** | Local only | Cloud + Local analytics |

### Sizing for 1500 QPS

| Component | Configuration |
|-----------|---------------|
| **Traffic Manager** | 6 replicas (vs 2 for 500 QPS) |
| **EKS Nodes** | m5.xlarge x4 (vs t3.large x3) |
| **Aurora Database** | db.r6g.2xlarge (vs db.r6g.large) |
| **Log Collector** | 2 replicas, 5Gi storage |
| **Cache** | 3 replicas (unchanged) |

## Prerequisites

### Required Boomi Credentials

Before deployment, obtain from Boomi Control Center:

1. **Boomi Cloud API Credentials**
   - Location: Control Center → Settings → API Credentials → Create New
   - Required: API Key + API Secret

2. **Area ID**
   - Location: Control Center → Settings → Area Management
   - Note your Cloud Area ID

3. **Access**
   - Ensure you have permissions to manage APIs in Boomi Cloud

### AWS Requirements

- Same as untethered deployment
- AWS CLI configured
- kubectl, eksctl, helm installed

## Architecture Overview

![CAM LE Tethered Mode Architecture](docs/images/cam-le-tethered-architecture.png)

*Figure 1: Boomi CAM LE 6.2 tethered mode deployment on AWS EKS showing Boomi Cloud connectivity, Log Collector, hybrid API deployment, and 1500 QPS capacity with 6 Traffic Manager replicas.*

### Key Components

**Boomi Cloud Integration**:
- API configuration syncs from Cloud Control Center every 15 minutes
- Log Collector uploads logs to Boomi Cloud in real-time
- Hybrid deployment: Some APIs execute on Boomi SaaS, others on local LE

**AWS Infrastructure (1500 QPS)**:
- **Traffic Manager**: 6 replicas for 1500 QPS sustained traffic
- **Log Collector**: 2 replicas with 5Gi persistent storage (tethered mode only)
- **Platform API**: 1 replica, internal-only access
- **Config UI**: 1 replica, admin interface
- **Cache**: 3 replicas (Apache Ignite)
- **Loader**: 1 replica, syncs config from Boomi Cloud
- **EKS Nodes**: 4 x m5.xlarge (4 vCPU, 16GB RAM each)
- **Aurora MySQL**: db.r6g.2xlarge primary + replica (Multi-AZ)

## Configuration Guide

### Step 1: Update Boomi SaaS Connection

Edit `config/my-config.env`:

```bash
# Boomi Cloud API Management Connection
export CAM_SAAS_API_ENDPOINT="https://api.boomi.com"
export CAM_SAAS_AREA_ID="your-actual-area-id"
export CAM_SAAS_API_KEY="your-api-key"
export CAM_SAAS_API_SECRET="your-api-secret"
```

### Step 2: Update Passwords

```bash
export CAM_DB_PASSWORD='YourStrongDBPassword123!'
export CAM_DML_PASSWORD='YourStrongDMLPassword123!'
export CAM_ADMIN_PASSWORD='YourStrongAdminPassword123!'
```

### Step 3: Verify Sizing

The template is pre-configured for 1500 QPS:
- 6 Traffic Manager replicas ✓
- m5.xlarge nodes ✓
- db.r6g.2xlarge Aurora ✓

## Deployment Process

### Deploy Base Infrastructure

Use the untethered deployment script **as-is** to deploy base infrastructure:

```bash
cd cam-le-ut-aws-eks-deployment
./scripts/deploy-cam-le-untethered-complete.sh --interactive
```

This creates:
- EKS cluster
- Aurora database
- All CAM LE components (except tethered features)

### Enable Tethered Mode

After base deployment completes:

```bash
cd ../cam-le-th-aws-eks-deployment
source config/my-config.env

# Create Boomi Cloud secrets
kubectl create secret generic boomi-cloud-cred \
  --from-literal=api-key=${CAM_SAAS_API_KEY} \
  --from-literal=api-secret=${CAM_SAAS_API_SECRET} \
  -n camle

# Update Helm values to tethered mode
cat > cam-le-tethered-values.yaml <<EOF
global:
  apimClusterMode: tethered
  boomiCloudEndpoint: ${CAM_SAAS_API_ENDPOINT}

trafficmanager:
  replicas: 6  # Scaled for 1500 QPS

logcollector:
  enabled: true
  replicas: 2
  persistence:
    enabled: true
    size: 5Gi
    storageClass: gp3
  datasource:
    pool:
      maxActive: 8
      maxIdle: 4
EOF

# Upgrade deployment to tethered mode
helm upgrade cam-le ../deploy/ \
  -f cam-le-tethered-values.yaml \
  -n camle
```

## Validation

### Verify Tethered Mode Active

```bash
# Check Loader syncing from Boomi Cloud
kubectl logs -l app=loader -n camle | grep "Cloud sync"

# Check Log Collector running
kubectl get pods -l app=logcollector -n camle
# Expected: logcollector-0, logcollector-1 (2/2 Running)

# Check persistent storage
kubectl get pvc -n camle | grep logcollector
```

### Test API Sync

1. Create a test API in Boomi Cloud Control Center
2. Wait 15 minutes (or trigger manual sync)
3. Verify API appears in LE:
   ```bash
   kubectl logs -l app=loader -n camle | grep "Synced API"
   ```

## Hybrid Deployment Setup

### Scenario: Some APIs on SaaS, Some on LE

**In Boomi Cloud Control Center**:
1. Navigate to API → Select API
2. Configure deployment target:
   - **Cloud**: API executes in Boomi SaaS
   - **Local Edition**: API executes in your LE cluster

**Traffic Manager automatically routes** based on configuration synced from Cloud.

## Troubleshooting

### Log Collector Not Uploading

```bash
# Check Log Collector logs
kubectl logs logcollector-0 -n camle -c logsync

# Verify Boomi Cloud credentials
kubectl get secret boomi-cloud-cred -n camle -o yaml
```

### APIs Not Syncing from Cloud

```bash
# Check Loader logs
kubectl logs -l app=loader -n camle | tail -100

# Force immediate sync
kubectl delete pod -l app=loader -n camle
```

### Connection to Boomi Cloud Failed

```bash
# Test connectivity
kubectl run -it --rm debug --image=curlimages/curl --restart=Never -n camle \
  -- curl -v ${CAM_SAAS_API_ENDPOINT}/health
```

## Cleanup

```bash
# Use untethered cleanup script (works for both modes)
cd ../cam-le-ut-aws-eks-deployment/scripts
./cleanup-all-resources.sh
```

## Next Steps

- Review [Tethered vs Untethered Differences](docs/TETHERED-DIFFERENCES.md)
- Configure [Hybrid SaaS+LE Routing](docs/HYBRID-SETUP.md)
- Monitor [Log Collector Performance](docs/LOG-COLLECTOR-GUIDE.md)

## Support

Refer to base deployment documentation:
- [Untethered Mode README](../cam-le-ut-aws-eks-deployment/README.md)
- [Architecture Validation](../cam-le-ut-aws-eks-deployment/docs/)
