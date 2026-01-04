#!/bin/bash
# Helper script to enable tethered mode on existing untethered deployment

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}  Enable Tethered Mode${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""

# Check if config is sourced
if [ -z "$CAM_SAAS_API_KEY" ]; then
    echo -e "${RED}ERROR: Configuration not sourced${NC}"
    echo "Run: source config/my-config.env"
    exit 1
fi

# Validate Boomi Cloud credentials
echo "Validating Boomi Cloud credentials..."
if [ -z "$CAM_SAAS_API_KEY" ] || [ -z "$CAM_SAAS_API_SECRET" ]; then
    echo -e "${RED}ERROR: Boomi Cloud credentials missing${NC}"
    echo "Update config/my-config.env with:"
    echo "  CAM_SAAS_API_KEY"
    echo "  CAM_SAAS_API_SECRET"
    exit 1
fi

echo -e "${GREEN}✓ Credentials configured${NC}"
echo ""

# Create Boomi Cloud secret
echo "Creating Boomi Cloud credentials secret..."
kubectl create secret generic boomi-cloud-cred \
  --from-literal=api-key=${CAM_SAAS_API_KEY} \
  --from-literal=api-secret=${CAM_SAAS_API_SECRET} \
  -n ${CAM_K8S_NAMESPACE:-camle} \
  --dry-run=client -o yaml | kubectl apply -f -

echo -e "${GREEN}✓ Secret created${NC}"
echo ""

# Create tethered Helm values
echo "Generating tethered mode Helm values..."
cat > cam-le-tethered-values.yaml <<EOF
# CAM LE 6.2 Tethered Mode - 1500 QPS Configuration
global:
  acceptEUA: true
  apimClusterMode: tethered
  boomiCloudEndpoint: ${CAM_SAAS_API_ENDPOINT:-https://api.boomi.com}
  apimImageRegistry: ${ECR_REGISTRY}/cam-le
  imagePullSecrets:
    - name: ecr-registry-secret
  k8sServiceType: LoadBalancer
  apimClusterName: ${CAM_APIM_CLUSTER_NAME:-camle-teth}
  enableProbes: true
  logging:
    includeFluentBitContainer: true
    appLogLocation: console

trafficmanager:
  replicas: 6  # 1500 QPS capacity
  resources:
    requests:
      cpu: "500m"
      memory: "1Gi"
    limits:
      cpu: "2000m"
      memory: "2Gi"
  service:
    annotations:
      service.beta.kubernetes.io/aws-load-balancer-type: "nlb"
      service.beta.kubernetes.io/aws-load-balancer-scheme: "internet-facing"
  datasource:
    pool:
      maxActive: 24  # Higher for 1500 QPS
      maxIdle: 12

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

echo -e "${GREEN}✓ Helm values generated${NC}"
echo ""

# Upgrade to tethered mode
echo "Upgrading deployment to tethered mode..."
echo "This will:"
echo "  - Enable Log Collector (2 replicas)"
echo "  - Scale Traffic Manager to 6 replicas"
echo "  - Enable Boomi Cloud sync"
echo ""
read -p "Continue? (y/n): " -n 1 -r
echo ""

if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Cancelled."
    exit 0
fi

helm upgrade cam-le ../../deploy/ \
  -f cam-le-tethered-values.yaml \
  -n ${CAM_K8S_NAMESPACE:-camle} \
  --wait --timeout 15m

echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}✅ Tethered Mode Enabled!${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""
echo "Verify deployment:"
echo "  kubectl get pods -n ${CAM_K8S_NAMESPACE:-camle}"
echo ""
echo "Check Log Collector:"
echo "  kubectl logs logcollector-0 -n ${CAM_K8S_NAMESPACE:-camle}"
echo ""
echo "Monitor API sync:"
echo "  kubectl logs -l app=loader -n ${CAM_K8S_NAMESPACE:-camle} | grep 'Cloud sync'"
echo ""
