output "s3_raw_bucket" {
  description = "S3 raw bucket name"
  value       = module.s3.raw_bucket_name
}

output "s3_stage_bucket" {
  description = "S3 stage bucket name"
  value       = module.s3.stage_bucket_name
}

output "s3_curated_bucket" {
  description = "S3 curated bucket name"
  value       = module.s3.curated_bucket_name
}

output "s3_scripts_bucket" {
  description = "S3 scripts bucket name"
  value       = module.s3.scripts_bucket_name
}

output "redshift_cluster_identifier" {
  description = "Redshift cluster identifier"
  value       = module.redshift.cluster_identifier
}

output "redshift_endpoint" {
  description = "Redshift cluster endpoint"
  value       = module.redshift.endpoint
  sensitive   = true
}

output "redshift_database_name" {
  description = "Redshift database name"
  value       = module.redshift.database_name
}

output "glue_database_name" {
  description = "Glue catalog database name"
  value       = module.glue.glue_database_name
}

output "glue_job_names" {
  description = "List of Glue job names"
  value       = module.glue.glue_job_names
}

output "lambda_function_names" {
  description = "List of Lambda function names"
  value       = module.lambda.function_names
}

output "monitoring_dashboard_name" {
  description = "CloudWatch dashboard name"
  value       = module.monitoring.dashboard_name
}

output "iam_glue_role_arn" {
  description = "Glue IAM role ARN"
  value       = module.iam.glue_role_arn
}

output "iam_redshift_role_arn" {
  description = "Redshift IAM role ARN"
  value       = module.iam.redshift_role_arn
}
