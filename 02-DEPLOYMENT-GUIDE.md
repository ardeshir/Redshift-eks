# COMPLETE DEPLOYMENT GUIDE

## Overview

This guide provides step-by-step instructions to deploy a Spring Boot API on AWS EKS Fargate that connects to your private Redshift cluster.

## Architecture

```
Internet → LoadBalancer (Public) → EKS Pods (Private) → Redshift (10.6.72.156:5439)
```

Your API runs **inside the VPC** with Redshift, enabling direct private network access.

## Prerequisites

### Required Tools

1. **AWS CLI** - Interact with AWS services
2. **Terraform** >= 1.5.0 - Infrastructure as Code
3. **kubectl** - Kubernetes CLI
4. **Docker** - Build container images
5. **Maven** (optional) - Build Java application locally

### AWS Requirements

- AWS account access (fsdi-nonprod or fsdi-prod)
- IAM permissions for:
  - EKS (create clusters)
  - EC2 (VPC, subnets, security groups)
  - IAM (create roles and policies)
  - ECR (create repositories)
  - Secrets Manager (create secrets)
- Existing VPC: vpc-0917b4eccd60c2783
- Redshift cluster: 10.6.72.156:5439
- Redshift credentials

## Deployment Steps

### Step 1: Prepare Your Environment

```bash
# Clone or download the project
cd redshift-eks-project

# Verify tools are installed
aws --version
terraform --version
kubectl version --client
docker --version

# Configure AWS credentials
aws configure
# Enter your Access Key, Secret Key, region (us-east-1)

# Verify access
aws sts get-caller-identity
```

### Step 2: Configure Terraform Variables

```bash
cd terraform/environments/dev

# Copy example file
cp terraform.tfvars.example terraform.tfvars

# Edit with your values
nano terraform.tfvars
```

**Required Configuration:**
```hcl
# Redshift Credentials (REQUIRED)
redshift_username = "admin"  # Your Redshift username
redshift_password = "YourSecurePassword123!"  # Your password

# Infrastructure Settings (pre-configured)
vpc_id = "vpc-0917b4eccd60c2783"
redshift_endpoint = "10.6.72.156:5439"
redshift_security_group_id = "sg-05d8e6c230fe55f97"
```

**IMPORTANT:** Never commit `terraform.tfvars` to version control!

### Step 3: Deploy Infrastructure with Terraform

```bash
# Initialize Terraform
terraform init

# Review the plan
terraform plan

# Expected resources to be created:
# - EKS Cluster
# - Fargate Profiles (2)
# - ECR Repository
# - Secrets Manager Secret
# - IAM Roles (3)
# - Security Groups (2)

# Apply the configuration
terraform apply

# Type 'yes' when prompted
# This takes 15-20 minutes
```

**Terraform will output:**
```
eks_cluster_name = "redshift-eks-cluster-dev"
ecr_repository_url = "123456789.dkr.ecr.us-east-1.amazonaws.com/redshift-api"
app_pod_role_arn = "arn:aws:iam::123456789:role/..."
```

### Step 4: Update Redshift Security Group

Allow Fargate pods to connect to Redshift:

```bash
# Get Fargate security group ID
FARGATE_SG=$(terraform output -raw fargate_pod_security_group_id)

# Add inbound rule to Redshift security group
aws ec2 authorize-security-group-ingress \
  --group-id sg-05d8e6c230fe55f97 \
  --protocol tcp \
  --port 5439 \
  --source-group $FARGATE_SG \
  --region us-east-1

# Verify the rule was added
aws ec2 describe-security-groups \
  --group-ids sg-05d8e6c230fe55f97 \
  --query 'SecurityGroups[0].IpPermissions'
```

### Step 5: Build and Push Docker Image

```bash
# Navigate to app directory
cd ../../../app

# Get ECR URL from Terraform
ECR_URL=$(cd ../terraform/environments/dev && terraform output -raw ecr_repository_url)

# Build Docker image
docker build -t redshift-api:latest .

# Tag for ECR
docker tag redshift-api:latest $ECR_URL:latest

# Login to ECR
aws ecr get-login-password --region us-east-1 | \
  docker login --username AWS --password-stdin $ECR_URL

# Push image
docker push $ECR_URL:latest

# Verify image is in ECR
aws ecr describe-images --repository-name redshift-api
```

### Step 6: Configure kubectl

```bash
# Go back to project root
cd ..

# Configure kubectl to use EKS cluster
aws eks update-kubeconfig \
  --name redshift-eks-cluster-dev \
  --region us-east-1

# Verify connection
kubectl cluster-info
kubectl get nodes

# You should see Fargate nodes
```

### Step 7: Deploy to Kubernetes

```bash
# Get app pod IAM role ARN
APP_ROLE_ARN=$(cd terraform/environments/dev && terraform output -json | jq -r '.app_pod_role_arn.value')

# Deploy ServiceAccount with IAM role
cat k8s/serviceaccount.yaml | \
  sed "s|\${APP_POD_ROLE_ARN}|$APP_ROLE_ARN|g" | \
  kubectl apply -f -

# Deploy application
cat k8s/deployment.yaml | \
  sed "s|\${ECR_REPOSITORY_URL}|$ECR_URL|g" | \
  kubectl apply -f -

# Deploy service (LoadBalancer)
kubectl apply -f k8s/service.yaml

# Watch deployment progress
kubectl get pods -w

# Wait for pods to be Running (Ctrl+C to exit watch)
```

### Step 8: Wait for LoadBalancer

```bash
# Check service status
kubectl get svc redshift-api -w

# Wait for EXTERNAL-IP to be assigned (takes 3-5 minutes)
# Ctrl+C to exit watch

# Get LoadBalancer URL
LB_URL=$(kubectl get svc redshift-api -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
echo "API Endpoint: http://$LB_URL"
```

### Step 9: Test the API

```bash
# Test health endpoint
curl http://$LB_URL/api/v1/health | jq .

# Expected response:
# {
#   "status": "UP",
#   "service": "redshift-api",
#   "redshift_connected": true
# }

# Test Redshift connection
curl http://$LB_URL/api/v1/test-connection | jq .

# Expected response:
# {
#   "connected": true,
#   "database": "dev",
#   "version": "PostgreSQL 8.0.2 on..."
# }

# List schemas
curl http://$LB_URL/api/v1/schemas | jq .

# List tables in public schema
curl http://$LB_URL/api/v1/schemas/public/tables | jq .

# Execute custom query
curl -X POST http://$LB_URL/api/v1/query \
  -H "Content-Type: application/json" \
  -d '{"query":"SELECT current_database(), current_user"}' | jq .
```

## Verification Checklist

- [ ] Terraform apply completed successfully
- [ ] EKS cluster is active
- [ ] ECR repository contains image
- [ ] Secrets Manager has credentials
- [ ] Security group allows Fargate → Redshift
- [ ] kubectl can connect to cluster
- [ ] 2 pods are Running
- [ ] LoadBalancer has EXTERNAL-IP
- [ ] Health check returns HTTP 200
- [ ] Test connection succeeds
- [ ] Can list schemas

## Troubleshooting

### Pods Not Starting

**Symptom:** Pods stuck in Pending or CrashLoopBackOff

**Check:**
```bash
kubectl describe pod <pod-name>
kubectl logs <pod-name>
```

**Common causes:**
- ImagePullBackOff: ECR permissions issue
- CrashLoopBackOff: Application error (check logs)

### Cannot Connect to Redshift

**Symptom:** "Connection refused" or timeout errors

**Check security groups:**
```bash
# Verify Fargate SG is allowed
aws ec2 describe-security-groups \
  --group-ids sg-05d8e6c230fe55f97 \
  --query 'SecurityGroups[0].IpPermissions[?ToPort==`5439`]'
```

**Test network from pod:**
```bash
kubectl exec <pod-name> -- nc -zv -w 5 10.6.72.156 5439
```

### Secrets Manager Access Denied

**Check ServiceAccount:**
```bash
kubectl describe serviceaccount redshift-api-sa
kubectl get pods -o yaml | grep serviceAccountName
```

**Verify IAM role annotation:**
```bash
kubectl get sa redshift-api-sa -o jsonpath='{.metadata.annotations}'
```

### LoadBalancer Not Getting IP

**Wait:** Can take 3-5 minutes

**Check events:**
```bash
kubectl describe svc redshift-api
kubectl get events --sort-by=.metadata.creationTimestamp
```

## Monitoring

### View Logs
```bash
# All pods
kubectl logs -l app=redshift-api --tail=100 -f

# Specific pod
kubectl logs <pod-name> -f
```

### Check Pod Health
```bash
kubectl get pods
kubectl describe pod <pod-name>
kubectl top pods
```

### Check Metrics
```bash
# Via API
curl http://$LB_URL/actuator/health
curl http://$LB_URL/actuator/metrics

# Via kubectl
kubectl top pods
```

## Updating the Application

### Update Code
```bash
# Make changes to app/src/
cd app

# Build new image
docker build -t redshift-api:v2 .
docker tag redshift-api:v2 $ECR_URL:v2
docker push $ECR_URL:v2

# Update deployment
kubectl set image deployment/redshift-api \
  redshift-api=$ECR_URL:v2

# Watch rollout
kubectl rollout status deployment/redshift-api
```

### Update Configuration
```bash
# Edit deployment
kubectl edit deployment redshift-api

# Or update and reapply
kubectl apply -f k8s/deployment.yaml
```

## Scaling

### Manual Scaling
```bash
# Scale to 5 replicas
kubectl scale deployment redshift-api --replicas=5

# Verify
kubectl get pods
```

### Auto-Scaling
```bash
# Create HPA
kubectl autoscale deployment redshift-api \
  --cpu-percent=70 \
  --min=2 \
  --max=10

# Check HPA status
kubectl get hpa
```

## Cleanup

### Delete Kubernetes Resources
```bash
kubectl delete -f k8s/
```

### Destroy Infrastructure
```bash
cd terraform/environments/dev
terraform destroy

# Type 'yes' when prompted
```

## Production Deployment

For production (fsdi-prod):

1. Update `terraform/environments/prod/terraform.tfvars`
2. Use separate Secrets Manager secret
3. Enable HTTPS with ACM certificate
4. Set up CloudWatch alarms
5. Configure auto-scaling
6. Enable AWS WAF
7. Implement rate limiting
8. Add authentication

## Next Steps

1. **Security:**
   - Add API authentication (JWT/OAuth2)
   - Enable HTTPS/TLS
   - Implement rate limiting

2. **Monitoring:**
   - Set up CloudWatch dashboards
   - Configure alarms
   - Implement distributed tracing

3. **Performance:**
   - Add connection pooling
   - Implement caching (Redis)
   - Optimize queries

4. **CI/CD:**
   - Set up GitHub Actions
   - Automate testing
   - Implement blue-green deployment

## Support

- **Diagnostics:** Run `./scripts/troubleshoot.sh`
- **Logs:** `kubectl logs -f deployment/redshift-api`
- **Events:** `kubectl get events --sort-by=.metadata.creationTimestamp`

---

**Congratulations!** Your Redshift API is now running on EKS Fargate! 🎉
