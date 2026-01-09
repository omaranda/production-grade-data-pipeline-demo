output "glue_database_name" {
  description = "Glue catalog database name"
  value       = aws_glue_catalog_database.main.name
}

output "glue_crawler_name" {
  description = "Glue crawler name"
  value       = aws_glue_crawler.raw.name
}

output "glue_job_names" {
  description = "List of Glue job names"
  value       = compact([
    var.enable_glue_jobs ? aws_glue_job.raw_to_stage[0].name : "",
    var.enable_glue_jobs ? aws_glue_job.stage_to_curated[0].name : ""
  ])
}
