# QUICKSTART GUIDE
# Get your Redshift API running in 15 minutes!

## Prerequisites (5 minutes)

Install required tools:
```bash
# AWS CLI
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip
sudo ./aws/install

# Terraform
wget https://releases.hashicorp.com/terraform/1.6.0/terraform_1.6.0_linux_amd64.zip
unzip terraform_1.6.0_linux_amd64.zip
sudo mv terraform /usr/local/bin/

# kubectl
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl

# Configure AWS
aws configure
aws sts get-caller-identity
```

## Step 1: Configure Credentials (2 minutes)

```bash
cd terraform/environments/dev
cp terraform.tfvars.example terraform.tfvars
nano terraform.tfvars
```

**Required: Add your Redshift credentials:**
```hcl
redshift_username = "your_username"
redshift_password = "your_secure_password"
```

## Step 2: Deploy (10 minutes)

```bash
cd ../../..
chmod +x scripts/*.sh
./scripts/deploy.sh dev
```

This will:
- ✅ Deploy EKS cluster
- ✅ Create ECR repository
- ✅ Build Docker image
- ✅ Deploy to Kubernetes
- ✅ Create LoadBalancer

## Step 3: Test (1 minute)

```bash
# Get LoadBalancer URL
LB_URL=$(kubectl get svc redshift-api -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')

# Test endpoints
curl http://$LB_URL/api/v1/health
curl http://$LB_URL/api/v1/test-connection

# Or use test script
./scripts/test-api.sh
```

## API Endpoints

- `GET /api/v1/health` - Health check
- `GET /api/v1/test-connection` - Test Redshift
- `GET /api/v1/database/info` - Database info
- `GET /api/v1/schemas` - List schemas
- `GET /api/v1/schemas/{schema}/tables` - List tables
- `POST /api/v1/query` - Execute SELECT query

## Troubleshooting

Having issues?
```bash
./scripts/troubleshoot.sh
kubectl logs -f deployment/redshift-api
```

## Common Issues

**1. Can't connect to Redshift**
```bash
# Add Fargate SG to Redshift
FARGATE_SG=$(cd terraform/environments/dev && terraform output -raw fargate_pod_security_group_id)
aws ec2 authorize-security-group-ingress \
  --group-id sg-05d8e6c230fe55f97 \
  --protocol tcp \
  --port 5439 \
  --source-group $FARGATE_SG
```

**2. Pods not starting**
```bash
kubectl describe pod <pod-name>
kubectl logs <pod-name>
```

**3. LoadBalancer pending**
Wait 3-5 minutes for AWS to provision

## What You Get

✅ EKS Fargate Cluster (no EC2 to manage)
✅ Spring Boot API with 8 endpoints
✅ Direct connection to Redshift (10.6.72.156:5439)
✅ Public LoadBalancer for external access
✅ Secure credentials in Secrets Manager
✅ High availability (2 replicas)

## Cost

Dev Environment: ~$126/month
- EKS: $73/month
- Fargate: $37/month  
- LoadBalancer: $16/month

## Cleanup

```bash
kubectl delete -f k8s/
cd terraform/environments/dev
terraform destroy
```

## Next Steps

1. Add authentication
2. Set up monitoring
3. Deploy to production
4. Implement CI/CD

---

**Total Time: 15-20 minutes from start to working API!**

Ready? Run: `./scripts/deploy.sh dev` 🚀
