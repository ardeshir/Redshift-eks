#!/bin/bash
# File: scripts/test-api.sh
# Test script for Redshift API

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

LB_URL=$(kubectl get svc redshift-api -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null)

if [ -z "$LB_URL" ]; then
    echo "LoadBalancer not found"
    exit 1
fi

API_URL="http://$LB_URL/api/v1"

echo -e "${GREEN}Testing API: $API_URL${NC}\n"

echo -e "${YELLOW}Test 1: Health Check${NC}"
curl -s "$API_URL/health" | jq .
echo ""

echo -e "${YELLOW}Test 2: Test Connection${NC}"
curl -s "$API_URL/test-connection" | jq .
echo ""

echo -e "${YELLOW}Test 3: Database Info${NC}"
curl -s "$API_URL/database/info" | jq .
echo ""

echo -e "${YELLOW}Test 4: List Schemas${NC}"
curl -s "$API_URL/schemas" | jq .
echo ""

echo -e "${GREEN}Tests completed!${NC}"

# ==========================================

#!/bin/bash
# File: scripts/troubleshoot.sh
# Troubleshooting script

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}Redshift API Troubleshooting${NC}\n"

echo -e "${YELLOW}1. Checking Pods${NC}"
kubectl get pods -o wide

echo -e "\n${YELLOW}2. Checking Service${NC}"
kubectl get svc redshift-api

echo -e "\n${YELLOW}3. Checking Pod Logs${NC}"
POD_NAME=$(kubectl get pods -l app=redshift-api -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
if [ ! -z "$POD_NAME" ]; then
    kubectl logs $POD_NAME --tail=50
fi

echo -e "\n${YELLOW}4. Checking Events${NC}"
kubectl get events --sort-by=.metadata.creationTimestamp | tail -10

echo -e "\n${YELLOW}5. Checking Security Groups${NC}"
aws ec2 describe-security-groups --group-ids sg-05d8e6c230fe55f97 --query 'SecurityGroups[0].IpPermissions' 2>/dev/null

echo -e "\n${GREEN}Troubleshooting Complete${NC}"
