# File: terraform/modules/eks/variables.tf

variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
}

variable "cluster_version" {
  description = "Kubernetes version"
  type        = string
  default     = "1.28"
}

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "private_subnet_ids" {
  description = "List of private subnet IDs"
  type        = list(string)
}

variable "public_subnet_ids" {
  description = "List of public subnet IDs"
  type        = list(string)
}

variable "eks_cluster_role_arn" {
  description = "ARN of the IAM role for EKS cluster"
  type        = string
}

variable "fargate_pod_execution_role_arn" {
  description = "ARN of the IAM role for Fargate"
  type        = string
}

variable "redshift_security_group_id" {
  description = "Security group ID of Redshift"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
}
