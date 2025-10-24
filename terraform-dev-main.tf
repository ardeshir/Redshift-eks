# Development Environment Configuration
# AWS Account: fsdi-nonprod
# File: terraform/environments/dev/main.tf

terraform {
  backend "s3" {
    bucket         = "fsdi-terraform-state-nonprod"
    key            = "redshift-eks/dev/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "terraform-state-lock-nonprod"
  }

  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.23"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Environment = "dev"
      Project     = "redshift-eks-api"
      ManagedBy   = "terraform"
      Account     = "fsdi-nonprod"
    }
  }
}

# Fetch existing VPC
data "aws_vpc" "existing" {
  id = var.vpc_id
}

# Fetch existing subnets
data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [var.vpc_id]
  }

  tags = {
    Type = "public"
  }
}

data "aws_subnets" "private" {
  filter {
    name   = "vpc-id"
    values = [var.vpc_id]
  }

  tags = {
    Type = "private"
  }
}

# ECR Repository
module "ecr" {
  source = "../../modules/ecr"

  repository_name = var.ecr_repository_name
  environment     = var.environment
}

# Secrets Manager for Redshift credentials
module "secrets" {
  source = "../../modules/secrets"

  secret_name       = var.redshift_secret_name
  redshift_endpoint = var.redshift_endpoint
  redshift_database = var.redshift_database
  redshift_username = var.redshift_username
  redshift_password = var.redshift_password
  environment       = var.environment
}

# IAM roles and policies
module "iam" {
  source = "../../modules/iam"

  cluster_name       = var.cluster_name
  ecr_repository_arn = module.ecr.repository_arn
  secrets_arn        = module.secrets.secret_arn
  environment        = var.environment
}

# EKS Cluster with Fargate
module "eks" {
  source = "../../modules/eks"

  cluster_name                   = var.cluster_name
  cluster_version                = var.cluster_version
  vpc_id                         = var.vpc_id
  private_subnet_ids             = data.aws_subnets.private.ids
  public_subnet_ids              = data.aws_subnets.public.ids
  eks_cluster_role_arn           = module.iam.eks_cluster_role_arn
  fargate_pod_execution_role_arn = module.iam.fargate_pod_execution_role_arn
  environment                    = var.environment
  redshift_security_group_id     = var.redshift_security_group_id
}

# Outputs
output "eks_cluster_endpoint" {
  description = "EKS cluster endpoint"
  value       = module.eks.cluster_endpoint
}

output "eks_cluster_name" {
  description = "EKS cluster name"
  value       = module.eks.cluster_name
}

output "ecr_repository_url" {
  description = "ECR repository URL"
  value       = module.ecr.repository_url
}

output "secrets_manager_arn" {
  description = "Secrets Manager ARN"
  value       = module.secrets.secret_arn
}

output "app_pod_role_arn" {
  description = "ARN of the IAM role for application pods"
  value       = module.iam.app_pod_role_arn
}

output "fargate_pod_security_group_id" {
  description = "Security group ID for Fargate pods"
  value       = module.eks.fargate_pod_security_group_id
}

output "configure_kubectl" {
  description = "Command to configure kubectl"
  value       = "aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks.cluster_name}"
}
