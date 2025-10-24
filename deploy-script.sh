#!/bin/bash
# File: scripts/deploy.sh
# Deployment script for Redshift API to EKS

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

ENVIRONMENT=${1:-dev}
AWS_REGION=${AWS_REGION:-us-east-1}
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)

echo -e "${GREEN}=================================${NC}"
echo -e "${GREEN}Redshift API Deployment${NC}"
echo -e "${GREEN}Environment: $ENVIRONMENT${NC}"
echo -e "${GREEN}=================================${NC}"

# Step 1: Deploy Terraform Infrastructure
echo -e "\n${YELLOW}Step 1: Deploying Terraform Infrastructure${NC}"
cd terraform/environments/$ENVIRONMENT

if [ ! -f "terraform.tfvars" ]; then
    echo -e "${RED}Error: terraform.tfvars not found${NC}"
    exit 1
fi

terraform init
terraform plan
read -p "Apply Terraform changes? (y/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    terraform apply -auto-approve
else
    echo -e "${RED}Deployment cancelled${NC}"
    exit 1
fi

# Get outputs
ECR_REPOSITORY_URL=$(terraform output -raw ecr_repository_url)
CLUSTER_NAME=$(terraform output -raw eks_cluster_name)
APP_POD_ROLE_ARN=$(terraform output -json | jq -r '.app_pod_role_arn.value')

cd ../../..

# Step 2: Build and Push Docker Image
echo -e "\n${YELLOW}Step 2: Building Docker Image${NC}"
cd app

docker build -t redshift-api:latest .
docker tag redshift-api:latest $ECR_REPOSITORY_URL:latest

echo "Logging in to ECR..."
aws ecr get-login-password --region $AWS_REGION | docker login --username AWS --password-stdin $ECR_REPOSITORY_URL

echo "Pushing image..."
docker push $ECR_REPOSITORY_URL:latest

cd ..

# Step 3: Configure kubectl
echo -e "\n${YELLOW}Step 3: Configuring kubectl${NC}"
aws eks update-kubeconfig --region $AWS_REGION --name $CLUSTER_NAME

# Step 4: Deploy to Kubernetes
echo -e "\n${YELLOW}Step 4: Deploying to Kubernetes${NC}"

cat k8s/serviceaccount.yaml | sed "s|\${APP_POD_ROLE_ARN}|$APP_POD_ROLE_ARN|g" | kubectl apply -f -
cat k8s/deployment.yaml | sed "s|\${ECR_REPOSITORY_URL}|$ECR_REPOSITORY_URL|g" | kubectl apply -f -
kubectl apply -f k8s/service.yaml

# Step 5: Wait for deployment
echo -e "\n${YELLOW}Step 5: Waiting for deployment${NC}"
kubectl rollout status deployment/redshift-api -n default --timeout=5m

# Step 6: Get service endpoint
echo -e "\n${YELLOW}Step 6: Getting Service Endpoint${NC}"
sleep 30

LOAD_BALANCER=$(kubectl get svc redshift-api -n default -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')

if [ -z "$LOAD_BALANCER" ]; then
    echo -e "${YELLOW}LoadBalancer not ready yet${NC}"
else
    echo -e "${GREEN}=================================${NC}"
    echo -e "${GREEN}Deployment Successful!${NC}"
    echo -e "${GREEN}API Endpoint: http://$LOAD_BALANCER${NC}"
    echo -e "${GREEN}=================================${NC}"
fi

echo -e "\n${GREEN}Deployment completed!${NC}"
