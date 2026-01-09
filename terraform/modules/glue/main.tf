variable "project_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "glue_database_name" {
  type = string
}

variable "enable_glue_jobs" {
  type = bool
}

variable "s3_raw_bucket" {
  type = string
}

variable "s3_stage_bucket" {
  type = string
}

variable "s3_curated_bucket" {
  type = string
}

variable "s3_scripts_bucket" {
  type = string
}

variable "glue_role_arn" {
  type = string
}

locals {
  name_prefix = "${var.project_name}-${var.environment}"
}

# Glue Catalog Database
resource "aws_glue_catalog_database" "main" {
  name = var.glue_database_name
}

# Glue Crawler for raw data
resource "aws_glue_crawler" "raw" {
  name          = "${local.name_prefix}-raw-crawler"
  role          = var.glue_role_arn
  database_name = aws_glue_catalog_database.main.name

  s3_target {
    path = "s3://${var.s3_raw_bucket}/raw"
  }

  schema_change_policy {
    delete_behavior = "LOG"
    update_behavior = "UPDATE_IN_DATABASE"
  }
}

# Glue Job: Raw to Stage (will be populated with script later)
resource "aws_glue_job" "raw_to_stage" {
  count = var.enable_glue_jobs ? 1 : 0

  name     = "${local.name_prefix}-raw-to-stage"
  role_arn = var.glue_role_arn

  command {
    name            = "glueetl"
    script_location = "s3://${var.s3_scripts_bucket}/glue_jobs/raw_to_stage.py"
    python_version  = "3"
  }

  default_arguments = {
    "--job-language"        = "python"
    "--job-bookmark-option" = "job-bookmark-enable"
    "--TempDir"             = "s3://${var.s3_scripts_bucket}/temp/"
    "--enable-metrics"      = "true"
    "--INPUT_PATH"          = "s3://${var.s3_raw_bucket}/raw/"
    "--OUTPUT_PATH"         = "s3://${var.s3_stage_bucket}/stage/"
  }

  max_retries       = 1
  timeout           = 60
  glue_version      = "4.0"
  number_of_workers = 2
  worker_type       = "G.1X"
}

# Glue Job: Stage to Curated
resource "aws_glue_job" "stage_to_curated" {
  count = var.enable_glue_jobs ? 1 : 0

  name     = "${local.name_prefix}-stage-to-curated"
  role_arn = var.glue_role_arn

  command {
    name            = "glueetl"
    script_location = "s3://${var.s3_scripts_bucket}/glue_jobs/stage_to_curated.py"
    python_version  = "3"
  }

  default_arguments = {
    "--job-language"        = "python"
    "--job-bookmark-option" = "job-bookmark-enable"
    "--TempDir"             = "s3://${var.s3_scripts_bucket}/temp/"
    "--enable-metrics"      = "true"
    "--INPUT_PATH"          = "s3://${var.s3_stage_bucket}/stage/"
    "--OUTPUT_PATH"         = "s3://${var.s3_curated_bucket}/curated/"
  }

  max_retries       = 1
  timeout           = 60
  glue_version      = "4.0"
  number_of_workers = 2
  worker_type       = "G.1X"
}
