output "raw_bucket_name" {
  description = "Raw data bucket name"
  value       = aws_s3_bucket.raw.id
}

output "raw_bucket_arn" {
  description = "Raw data bucket ARN"
  value       = aws_s3_bucket.raw.arn
}

output "stage_bucket_name" {
  description = "Stage data bucket name"
  value       = aws_s3_bucket.stage.id
}

output "stage_bucket_arn" {
  description = "Stage data bucket ARN"
  value       = aws_s3_bucket.stage.arn
}

output "curated_bucket_name" {
  description = "Curated data bucket name"
  value       = aws_s3_bucket.curated.id
}

output "curated_bucket_arn" {
  description = "Curated data bucket ARN"
  value       = aws_s3_bucket.curated.arn
}

output "scripts_bucket_name" {
  description = "Scripts bucket name"
  value       = aws_s3_bucket.scripts.id
}

output "scripts_bucket_arn" {
  description = "Scripts bucket ARN"
  value       = aws_s3_bucket.scripts.arn
}
