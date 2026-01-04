# Tethered vs Untethered Mode - Key Differences

## Decision Guide

**Choose Tethered Mode if you**:
- Want to manage APIs in Boomi Cloud Control Center
- Need centralized logging and analytics in Boomi Cloud
- Run a hybrid deployment (some APIs on SaaS, some on LE)
- Want Boomi to automatically handle configuration sync

**Choose Untethered Mode if you**:
- Want complete independence from Boomi SaaS
- Prefer local configuration management
- Don't need Boomi Cloud analytics
- Want lower operational complexity

## Feature Comparison

| Feature | Untethered Mode | Tethered Mode |
|---------|----------------|---------------|
| **Configuration Management** | Local Config UI | Boomi Cloud Control Center |
| **Configuration Storage** | Local MySQL database | Boomi Cloud (synced to local every 15 min) |
| **Log Collector** | ❌ Disabled (logs local only) | ✅ Enabled (uploads to Boomi Cloud) |
| **API Deployment** | All APIs local | Hybrid: Some SaaS, some LE |
| **Reporting & Analytics** | Local only | Boomi Cloud + Local |
| **Audit Logs** | Local database | Boomi Cloud (centralized) |
| **Configuration Sync** | Not applicable | Every 15 minutes (configurable to 5 min) |
| **Internet Dependency** | None (fully air-gapped capable) | **Required** (connects to Boomi Cloud) |
| **Conversion** | Can convert TO tethered | ❌ Cannot convert BACK to untethered |

## Operational Differences

### API Configuration Workflow

**Untethered**:
1. Open Local Config UI
2. Create/modify API
3. Changes immediate (local database)

**Tethered**:
1. Open Boomi Cloud Control Center
2. Create/modify API
3. LE syncs changes within 15 minutes
4. Changes propagate to LE cluster

### Logging

**Untethered**:
```
Traffic Manager → Fluent Bit → Local stdout/stderr
```
- Logs available via `kubectl logs`
- Forward to external systems (Splunk, ELK, CloudWatch)
- User configures forwarding

**Tethered**:
```
Traffic Manager → Fluent Bit → Log Collector → Logsync → Boomi Cloud
```
- Logs automatically sent to Boomi Cloud
- Centralized analytics in Boomi Control Center
- Log Collector uses 5Gi persistent storage per pod

## Component Differences

### Log Collector (Tethered Only)

**Not Deployed in Untethered Mode**

**Deployed in Tethered Mode**:
```yaml
logcollector:
  enabled: true
  replicas: 2
  persistence:
    enabled: true
    size: 5Gi
  image: cam-le-logsync:v6.2.0
```

### Helm Values

**Untethered**:
```yaml
global:
  apimClusterMode: untethered
```

**Tethered**:
```yaml
global:
  apimClusterMode: tethered
  boomiCloudEndpoint: https://api.boomi.com
```

## Network Requirements

### Untethered
- **Inbound**: LoadBalancer ports (443, 8080)
- **Outbound**: None required (can be fully air-gapped)

### Tethered
- **Inbound**: Same as untethered
- **Outbound**: 
  - Boomi Cloud API: `https://api.boomi.com:443`
  - Log Upload: `https://logs.boomi.com:443`
  - Required for: API sync, log upload

## Security Considerations

### Secrets Required

**Untethered**:
- Database passwords
- Admin passwords
- SSL certificates

**Tethered** (adds):
- Boomi Cloud API Key
- Boomi Cloud API Secret
- Area routing configuration

### Data Flow

**Untethered**: All data stays in your infrastructure

**Tethered**: 
- API configurations: Boomi Cloud → LE
- Logs: LE → Boomi Cloud
- API traffic: Stays local (not routed through SaaS)

## Migration Between Modes

### Untethered → Tethered ✅ Supported

Can switch from untethered to tethered:
1. Configure Boomi Cloud credentials
2. Update Helm values to tethered mode
3. Deploy Log Collector
4. Redeploy with tethered configuration

**WARNING**: Audit logs from local database NOT migrated to Cloud

### Tethered → Untethered ❌ NOT Supported

Once in tethered mode, **cannot revert to untethered**.

**Workaround**: Fresh deployment in untethered mode
- Requires redeployment
- Must manually recreate API configurations
- Loses Cloud audit history

## Use Cases

### Best for Untethered

- On-premises deployments with no internet
- Highly regulated industries (financial, healthcare)
- Complete data sovereignty required
- Air-gapped environments
- Dev/test environments

### Best for Tethered

- **Hybrid cloud strategies** (some APIs SaaS, some LE)
- Centralized management across multiple LE clusters
- Leverage Boomi Cloud analytics and reporting
- Simplified configuration management
- This deployment: Mix of on-prem and cloud APIs

## Summary

**This tethered deployment** is ideal when:
- You have a mix of cloud and on-premises APIs
- You want Boomi Cloud's centralized management
- You need 1500 QPS capacity with multi-cluster potential
- You're willing to depend on internet connectivity

The trade-off is **internet dependency** in exchange for **centralized management** and **hybrid deployment flexibility**.
