variable "project_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "node_type" {
  type = string
}

variable "number_of_nodes" {
  type = number
}

variable "database_name" {
  type = string
}

variable "master_username" {
  type = string
}

variable "master_password" {
  type      = string
  sensitive = true
}

variable "redshift_role_arn" {
  type = string
}

variable "s3_curated_bucket_arn" {
  type = string
}

locals {
  cluster_identifier = "${var.project_name}-${var.environment}-cluster"
}

# Redshift Subnet Group
resource "aws_redshift_subnet_group" "main" {
  name       = "${local.cluster_identifier}-subnet-group"
  subnet_ids = data.aws_subnets.default.ids

  tags = {
    Name = "${local.cluster_identifier}-subnet-group"
  }
}

# Security Group for Redshift
resource "aws_security_group" "redshift" {
  name        = "${local.cluster_identifier}-sg"
  description = "Security group for Redshift cluster"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "Redshift port"
    from_port   = 5439
    to_port     = 5439
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]  # Restrict this in production
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${local.cluster_identifier}-sg"
  }
}

# Redshift Cluster
resource "aws_redshift_cluster" "main" {
  cluster_identifier  = local.cluster_identifier
  database_name       = var.database_name
  master_username     = var.master_username
  master_password     = var.master_password
  node_type           = var.node_type
  number_of_nodes     = var.number_of_nodes
  cluster_type        = var.number_of_nodes > 1 ? "multi-node" : "single-node"

  cluster_subnet_group_name    = aws_redshift_subnet_group.main.name
  vpc_security_group_ids       = [aws_security_group.redshift.id]
  publicly_accessible          = true
  encrypted                    = true
  enhanced_vpc_routing         = false
  automated_snapshot_retention_period = 1
  skip_final_snapshot          = true

  iam_roles = [var.redshift_role_arn]

  tags = {
    Name        = local.cluster_identifier
    Environment = var.environment
  }
}

# Data sources for VPC
data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}
