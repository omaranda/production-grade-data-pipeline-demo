# Development Environment Configuration

environment = "dev"
aws_region  = "us-east-1"

# Redshift Configuration (small for dev)
redshift_node_type        = "dc2.large"
redshift_number_of_nodes  = 1
redshift_database_name    = "analytics"
redshift_master_username  = "admin"
# Set REDSHIFT_MASTER_PASSWORD environment variable or pass via -var

# Glue Configuration
glue_database_name = "de_analytics_dev"
enable_glue_jobs   = true

# Monitoring
alert_email = ""  # Optional: add your email for alerts

# Tags
tags = {
  Environment = "dev"
  Project     = "data-engineering-portfolio"
  CostCenter  = "learning"
}
