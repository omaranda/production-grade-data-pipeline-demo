# Production Environment Configuration

environment = "prod"
aws_region  = "us-east-1"

# Redshift Configuration (larger for prod)
redshift_node_type        = "dc2.large"
redshift_number_of_nodes  = 2
redshift_database_name    = "analytics"
redshift_master_username  = "admin"
# Set REDSHIFT_MASTER_PASSWORD environment variable or pass via -var

# Glue Configuration
glue_database_name = "de_analytics_prod"
enable_glue_jobs   = true

# Monitoring
alert_email = ""  # Add your email for alerts

# Tags
tags = {
  Environment = "prod"
  Project     = "data-engineering-portfolio"
  CostCenter  = "production"
}
