# Development Environment Variables
# File: terraform/environments/dev/variables.tf

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "vpc_id" {
  description = "Existing VPC ID"
  type        = string
  default     = "vpc-0917b4eccd60c2783"
}

variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
  default     = "redshift-eks-cluster-dev"
}

variable "cluster_version" {
  description = "Kubernetes version"
  type        = string
  default     = "1.28"
}

variable "ecr_repository_name" {
  description = "ECR repository name"
  type        = string
  default     = "redshift-api"
}

variable "redshift_secret_name" {
  description = "Secrets Manager secret name"
  type        = string
  default     = "redshift/db/credentials-dev"
}

variable "redshift_endpoint" {
  description = "Redshift cluster endpoint"
  type        = string
  default     = "10.6.72.156:5439"
}

variable "redshift_database" {
  description = "Redshift database name"
  type        = string
  default     = "dev"
}

variable "redshift_username" {
  description = "Redshift master username"
  type        = string
  sensitive   = true
}

variable "redshift_password" {
  description = "Redshift master password"
  type        = string
  sensitive   = true
}

variable "redshift_security_group_id" {
  description = "Redshift security group ID"
  type        = string
  default     = "sg-05d8e6c230fe55f97"
}
