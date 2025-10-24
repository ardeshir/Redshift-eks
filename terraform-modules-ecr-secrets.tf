# ECR Module
# File: terraform/modules/ecr/main.tf

resource "aws_ecr_repository" "app" {
  name                 = var.repository_name
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = {
    Name        = var.repository_name
    Environment = var.environment
  }
}

resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep last 10 images"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = ["v"]
          countType     = "imageCountMoreThan"
          countNumber   = 10
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}

output "repository_arn" {
  value = aws_ecr_repository.app.arn
}

output "repository_url" {
  value = aws_ecr_repository.app.repository_url
}

output "repository_name" {
  value = aws_ecr_repository.app.name
}

# ========================================

# Secrets Manager Module
# File: terraform/modules/secrets/main.tf

resource "aws_secretsmanager_secret" "redshift_credentials" {
  name        = var.secret_name
  description = "Redshift database credentials"

  recovery_window_in_days = var.environment == "prod" ? 30 : 7

  tags = {
    Name        = var.secret_name
    Environment = var.environment
  }
}

resource "aws_secretsmanager_secret_version" "redshift_credentials" {
  secret_id = aws_secretsmanager_secret.redshift_credentials.id

  secret_string = jsonencode({
    username = var.redshift_username
    password = var.redshift_password
    endpoint = var.redshift_endpoint
    database = var.redshift_database
    port     = 5439
  })
}

output "secret_arn" {
  value = aws_secretsmanager_secret.redshift_credentials.arn
}

output "secret_name" {
  value = aws_secretsmanager_secret.redshift_credentials.name
}
