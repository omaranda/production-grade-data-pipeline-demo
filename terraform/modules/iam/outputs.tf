output "glue_role_arn" {
  description = "Glue service role ARN"
  value       = aws_iam_role.glue.arn
}

output "glue_role_name" {
  description = "Glue service role name"
  value       = aws_iam_role.glue.name
}

output "redshift_role_arn" {
  description = "Redshift service role ARN"
  value       = aws_iam_role.redshift.arn
}

output "redshift_role_name" {
  description = "Redshift service role name"
  value       = aws_iam_role.redshift.name
}

output "lambda_role_arn" {
  description = "Lambda service role ARN"
  value       = aws_iam_role.lambda.arn
}

output "lambda_role_name" {
  description = "Lambda service role name"
  value       = aws_iam_role.lambda.name
}
