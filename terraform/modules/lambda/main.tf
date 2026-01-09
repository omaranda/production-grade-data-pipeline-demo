variable "project_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "lambda_role_arn" {
  type = string
}

variable "s3_raw_bucket" {
  type = string
}

variable "glue_database" {
  type = string
}

locals {
  function_name = "${var.project_name}-${var.environment}-trigger"
}

# Placeholder for Lambda function (will be implemented later)
# Lambda function to trigger Glue jobs on S3 events

output "placeholder" {
  value = "Lambda functions will be implemented in later phase"
}
