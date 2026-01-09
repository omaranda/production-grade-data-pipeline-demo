terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = merge(
      var.tags,
      {
        Project     = var.project_name
        Environment = var.environment
        ManagedBy   = "Terraform"
      }
    )
  }
}

# Local variables
locals {
  project_prefix = "${var.project_name}-${var.environment}"
  common_tags = merge(
    var.tags,
    {
      Project     = var.project_name
      Environment = var.environment
    }
  )
}

# IAM Module
module "iam" {
  source = "./modules/iam"

  project_name = var.project_name
  environment  = var.environment
}

# S3 Module
module "s3" {
  source = "./modules/s3"

  project_name = var.project_name
  environment  = var.environment
}

# Glue Module
module "glue" {
  source = "./modules/glue"

  project_name        = var.project_name
  environment         = var.environment
  glue_database_name  = var.glue_database_name
  enable_glue_jobs    = var.enable_glue_jobs
  s3_raw_bucket       = module.s3.raw_bucket_name
  s3_stage_bucket     = module.s3.stage_bucket_name
  s3_curated_bucket   = module.s3.curated_bucket_name
  s3_scripts_bucket   = module.s3.scripts_bucket_name
  glue_role_arn       = module.iam.glue_role_arn
}

# Redshift Module
module "redshift" {
  source = "./modules/redshift"

  project_name            = var.project_name
  environment             = var.environment
  node_type               = var.redshift_node_type
  number_of_nodes         = var.redshift_number_of_nodes
  database_name           = var.redshift_database_name
  master_username         = var.redshift_master_username
  master_password         = var.redshift_master_password
  redshift_role_arn       = module.iam.redshift_role_arn
  s3_curated_bucket_arn   = module.s3.curated_bucket_arn
}

# Lambda Module
module "lambda" {
  source = "./modules/lambda"

  project_name      = var.project_name
  environment       = var.environment
  lambda_role_arn   = module.iam.lambda_role_arn
  s3_raw_bucket     = module.s3.raw_bucket_name
  glue_database     = module.glue.glue_database_name
}

# Monitoring Module
module "monitoring" {
  source = "./modules/monitoring"

  project_name        = var.project_name
  environment         = var.environment
  alert_email         = var.alert_email
  redshift_cluster_id = module.redshift.cluster_identifier
  glue_job_names      = module.glue.glue_job_names
  lambda_function_names = module.lambda.function_names
}
