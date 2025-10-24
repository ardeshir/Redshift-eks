#!/bin/bash
# SETUP SCRIPT - Automatically creates project structure
# Run this after downloading all artifact files

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${GREEN}=================================${NC}"
echo -e "${GREEN}Redshift EKS Project Setup${NC}"
echo -e "${GREEN}=================================${NC}\n"

# Create directory structure
echo -e "${YELLOW}Creating directory structure...${NC}"

mkdir -p redshift-eks-project/{terraform/{environments/dev,modules/{ecr,eks,iam,secrets}},app/src/main/{java/com/fsdi/redshift/{config,service,controller},resources},k8s,scripts,docs}

echo -e "${GREEN}✓ Directory structure created${NC}\n"

# Move documentation files
echo -e "${YELLOW}Setting up documentation...${NC}"
cp 00-START-HERE-README.md redshift-eks-project/README.md
cp 01-QUICKSTART.md redshift-eks-project/docs/
cp 02-DEPLOYMENT-GUIDE.md redshift-eks-project/docs/
cp 00-MASTER-FILE-INDEX.md redshift-eks-project/docs/
echo -e "${GREEN}✓ Documentation set up${NC}\n"

# Move Terraform files
echo -e "${YELLOW}Setting up Terraform files...${NC}"
cp terraform-dev-main.tf redshift-eks-project/terraform/environments/dev/main.tf
cp terraform-dev-variables.tf redshift-eks-project/terraform/environments/dev/variables.tf
cp terraform-dev-tfvars-example.txt redshift-eks-project/terraform/environments/dev/terraform.tfvars.example

cp terraform-module-eks-main.tf redshift-eks-project/terraform/modules/eks/main.tf
cp terraform-module-eks-variables.tf redshift-eks-project/terraform/modules/eks/variables.tf
cp terraform-module-iam-main.tf redshift-eks-project/terraform/modules/iam/main.tf
echo -e "${GREEN}✓ Terraform files set up${NC}\n"

# Split ECR and Secrets modules
echo -e "${YELLOW}Splitting ECR and Secrets modules...${NC}"
head -n 42 terraform-modules-ecr-secrets.tf > redshift-eks-project/terraform/modules/ecr/main.tf
tail -n +46 terraform-modules-ecr-secrets.tf > redshift-eks-project/terraform/modules/secrets/main.tf
echo -e "${GREEN}✓ Modules split${NC}\n"

# Move application files
echo -e "${YELLOW}Setting up application files...${NC}"
cp app-pom.xml redshift-eks-project/app/pom.xml
cp app-Dockerfile redshift-eks-project/app/Dockerfile
cp app-application.yml redshift-eks-project/app/src/main/resources/application.yml
echo -e "${GREEN}✓ Application config set up${NC}\n"

# Split Java source files
echo -e "${YELLOW}Extracting Java source files...${NC}"
echo "You'll need to manually split app-java-source-files.java into:"
echo "  - RedshiftApiApplication.java"
echo "  - config/RedshiftConfig.java"
echo "  - service/RedshiftService.java"
echo "  - controller/RedshiftController.java"
echo -e "${YELLOW}See the file - it has clear separators${NC}\n"

# Split Kubernetes manifests
echo -e "${YELLOW}Extracting Kubernetes manifests...${NC}"
csplit -f redshift-eks-project/k8s/temp- kubernetes-manifests.yaml '/^---$/' '{*}' 2>/dev/null || true
mv redshift-eks-project/k8s/temp-00 redshift-eks-project/k8s/serviceaccount.yaml 2>/dev/null || true
mv redshift-eks-project/k8s/temp-01 redshift-eks-project/k8s/deployment.yaml 2>/dev/null || true
mv redshift-eks-project/k8s/temp-02 redshift-eks-project/k8s/service.yaml 2>/dev/null || true
rm -f redshift-eks-project/k8s/temp-* 2>/dev/null || true
echo -e "${GREEN}✓ Kubernetes manifests extracted${NC}\n"

# Move scripts
echo -e "${YELLOW}Setting up scripts...${NC}"
cp deploy-script.sh redshift-eks-project/scripts/deploy.sh
chmod +x redshift-eks-project/scripts/deploy.sh

echo "Extracting test and troubleshoot scripts..."
head -n 27 test-troubleshoot-scripts.sh > redshift-eks-project/scripts/test-api.sh
tail -n +31 test-troubleshoot-scripts.sh > redshift-eks-project/scripts/troubleshoot.sh
chmod +x redshift-eks-project/scripts/*.sh
echo -e "${GREEN}✓ Scripts set up${NC}\n"

# Create .gitignore
echo -e "${YELLOW}Creating .gitignore...${NC}"
cat > redshift-eks-project/.gitignore << 'EOF'
# Terraform
**/.terraform/
**/.terraform.lock.hcl
**/terraform.tfstate
**/terraform.tfstate.*
**/terraform.tfvars

# Maven
app/target/
*.jar
*.war

# IDE
.idea/
*.iml
.vscode/

# Logs
*.log

# Secrets
*secret*
*password*
!terraform/modules/secrets/

# OS
.DS_Store
EOF
echo -e "${GREEN}✓ .gitignore created${NC}\n"

# Final instructions
echo -e "${GREEN}=================================${NC}"
echo -e "${GREEN}Setup Complete!${NC}"
echo -e "${GREEN}=================================${NC}\n"

echo -e "${YELLOW}Next Steps:${NC}\n"

echo "1. MANUALLY extract Java files from app-java-source-files.java"
echo "   Place them in: redshift-eks-project/app/src/main/java/com/fsdi/redshift/"
echo ""

echo "2. Configure Terraform:"
echo "   cd redshift-eks-project/terraform/environments/dev"
echo "   cp terraform.tfvars.example terraform.tfvars"
echo "   nano terraform.tfvars  # ADD YOUR REDSHIFT CREDENTIALS"
echo ""

echo "3. Deploy:"
echo "   cd ../../.."
echo "   ./scripts/deploy.sh dev"
echo ""

echo -e "${GREEN}Project structure is ready in: redshift-eks-project/${NC}\n"

echo "For detailed instructions, see:"
echo "  - redshift-eks-project/README.md"
echo "  - redshift-eks-project/docs/01-QUICKSTART.md"
echo "  - redshift-eks-project/docs/02-DEPLOYMENT-GUIDE.md"

echo -e "\n${GREEN}Good luck! 🚀${NC}"
