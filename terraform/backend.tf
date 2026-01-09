# Terraform Backend Configuration
# Uncomment and configure after creating S3 bucket and DynamoDB table for state management

# terraform {
#   backend "s3" {
#     bucket         = "de-portfolio-terraform-state"
#     key            = "terraform.tfstate"
#     region         = "us-east-1"
#     encrypt        = true
#     dynamodb_table = "de-portfolio-terraform-locks"
#   }
# }

# To set up remote backend:
# 1. Create S3 bucket: aws s3 mb s3://de-portfolio-terraform-state
# 2. Enable versioning: aws s3api put-bucket-versioning --bucket de-portfolio-terraform-state --versioning-configuration Status=Enabled
# 3. Create DynamoDB table: aws dynamodb create-table --table-name de-portfolio-terraform-locks --attribute-definitions AttributeName=LockID,AttributeType=S --key-schema AttributeName=LockID,KeyType=HASH --billing-mode PAY_PER_REQUEST
# 4. Uncomment the backend configuration above
# 5. Run: terraform init -migrate-state
