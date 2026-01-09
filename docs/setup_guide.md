# Setup Guide

Copyright 2024 Omar Miranda
Licensed under the Apache License, Version 2.0

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [AWS Account Setup](#aws-account-setup)
3. [Local Environment Setup](#local-environment-setup)
4. [Infrastructure Deployment](#infrastructure-deployment)
5. [First Pipeline Execution](#first-pipeline-execution)
6. [Verification](#verification)
7. [Cost Management](#cost-management)
8. [Troubleshooting](#troubleshooting)

## Prerequisites

### Required Software

- **Python 3.11+**: Data generators and ETL framework
- **Terraform 1.5+**: Infrastructure as Code
- **AWS CLI v2**: AWS resource management
- **Git**: Version control
- **PostgreSQL Client (psql)**: Redshift queries

### Required AWS Services

- AWS Account with Administrator access
- AWS CLI configured with credentials
- Sufficient service quotas:
  - Redshift clusters: 1
  - S3 buckets: 4
  - Glue jobs: 2
  - Lambda functions: 1

### Estimated Costs

**Development Environment** (with automation):
- Redshift (dc2.large, 8 hours/day): ~$24/month
- S3 Storage (50 GB): ~$1.15/month
- Glue Jobs (5 runs/day): ~$5/month
- Data Transfer: ~$2/month
- **Total**: ~$32/month

**Production Environment** (24/7):
- Redshift (dc2.large): ~$180/month
- S3 Storage (500 GB): ~$11.50/month
- Glue Jobs (20 runs/day): ~$20/month
- Data Transfer: ~$10/month
- **Total**: ~$221/month

**Cost Optimization**: Use [`scripts/stop.sh`](../scripts/stop.sh) to pause Redshift when not in use (saves ~$6/day).

## AWS Account Setup

### Step 1: Create IAM User for Terraform

```bash
# Create IAM user with programmatic access
aws iam create-user --user-name terraform-admin

# Attach administrator policy (for initial setup)
aws iam attach-user-policy \
  --user-name terraform-admin \
  --policy-arn arn:aws:iam::aws:policy/AdministratorAccess

# Create access keys
aws iam create-access-key --user-name terraform-admin
```

**Note**: Save the Access Key ID and Secret Access Key securely.

### Step 2: Configure AWS CLI Profile

```bash
# Configure AWS CLI with the new credentials
aws configure --profile data-engineering-portfolio

# Test the configuration
aws sts get-caller-identity --profile data-engineering-portfolio
```

Expected output:
```json
{
    "UserId": "AIDAXXXXXXXXXXXXXXXXX",
    "Account": "123456789012",
    "Arn": "arn:aws:iam::123456789012:user/terraform-admin"
}
```

### Step 3: Set Default Region

Edit `~/.aws/config`:
```ini
[profile data-engineering-portfolio]
region = us-east-1
output = json
```

**Recommendation**: Choose region based on:
- Your geographic location (lower latency)
- Data residency requirements
- Service availability

## Local Environment Setup

### Step 1: Clone Repository

```bash
git clone https://github.com/omaranda/production-grade-data-pipeline-demo.git
cd production-grade-data-pipeline-demo
```

### Step 2: Run Installation Script

```bash
chmod +x scripts/install.sh
./scripts/install.sh
```

The script will:
1. Check for required dependencies
2. Install missing tools (if package manager available)
3. Create Python virtual environment
4. Install Python packages
5. Validate AWS credentials
6. Create `.env` file from template

### Step 3: Verify Installation

```bash
# Check Python version
python --version  # Should be 3.11+

# Check Terraform version
terraform version  # Should be 1.5+

# Check AWS CLI version
aws --version  # Should be 2.x

# Activate virtual environment
source venv/bin/activate

# Verify Python packages
pip list | grep boto3
```

### Step 4: Configure Environment Variables

Edit the `.env` file created by the installation script:

```bash
# AWS Configuration
export AWS_PROFILE=data-engineering-portfolio
export AWS_REGION=us-east-1
export AWS_ACCOUNT_ID=123456789012

# Project Configuration
export PROJECT_NAME=data-engineering-portfolio
export ENVIRONMENT=dev  # or 'prod'

# Redshift Configuration
export REDSHIFT_DB_NAME=analytics
export REDSHIFT_MASTER_USER=admin
export REDSHIFT_MASTER_PASSWORD=YourSecurePassword123!

# S3 Configuration
export S3_BUCKET_PREFIX=de-portfolio-${AWS_ACCOUNT_ID}

# Notification Email (for CloudWatch alarms)
export ALERT_EMAIL=your-email@example.com
```

**Security Note**: Never commit `.env` file to Git (already in `.gitignore`).

Load environment variables:
```bash
source .env
```

## Infrastructure Deployment

### Step 1: Initialize Terraform Backend (First Time Only)

The project uses S3 backend for Terraform state. Create the backend bucket:

```bash
# Create S3 bucket for Terraform state
aws s3 mb s3://terraform-state-${AWS_ACCOUNT_ID} --region ${AWS_REGION}

# Enable versioning
aws s3api put-bucket-versioning \
  --bucket terraform-state-${AWS_ACCOUNT_ID} \
  --versioning-configuration Status=Enabled

# Create DynamoDB table for state locking
aws dynamodb create-table \
  --table-name terraform-state-lock \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region ${AWS_REGION}
```

Update `terraform/backend.tf` with your bucket name:
```hcl
terraform {
  backend "s3" {
    bucket         = "terraform-state-<YOUR_ACCOUNT_ID>"
    key            = "data-engineering-portfolio/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "terraform-state-lock"
    encrypt        = true
  }
}
```

### Step 2: Deploy Infrastructure

```bash
# Run the deployment script
./scripts/deploy.sh dev
```

The script will:
1. Initialize Terraform
2. Plan infrastructure changes
3. Apply configuration (creates ~30 resources)
4. Upload Glue job scripts to S3
5. Create Redshift database schemas
6. Display connection details

**Deployment time**: ~15-20 minutes (Redshift cluster creation is slowest)

### Step 3: Verify Deployment

```bash
# Check deployment status
./scripts/status.sh
```

Expected output:
```
=== AWS Resource Status ===

Redshift Cluster: available
  Endpoint: redshift-cluster-dev.xxxxx.us-east-1.redshift.amazonaws.com:5439
  Status: available
  Nodes: 1

S3 Buckets:
  ✓ de-portfolio-123456789012-raw (0 objects, 0 GB)
  ✓ de-portfolio-123456789012-stage (0 objects, 0 GB)
  ✓ de-portfolio-123456789012-curated (0 objects, 0 GB)
  ✓ de-portfolio-123456789012-scripts (2 objects, 0.1 GB)

Glue Jobs:
  ✓ raw-to-stage-job (Never run)
  ✓ stage-to-curated-job (Never run)

Estimated Monthly Cost: $32
```

## First Pipeline Execution

### Step 1: Generate Sample Data

```bash
./scripts/load_sample_data.sh
```

This will:
1. Generate synthetic data:
   - 10,000 customers
   - 1,000 products
   - 50,000 transactions
2. Upload to S3 raw zone
3. Trigger Glue crawlers

**Data volume**: ~25 MB CSV files

### Step 2: Run Complete Pipeline

```bash
./scripts/run_pipeline.sh
```

The pipeline will:
1. Read raw CSV files
2. Execute raw-to-stage Glue job (~3 minutes)
3. Execute stage-to-curated Glue job (~5 minutes)
4. Load data into Redshift (~2 minutes)
5. Run sample analytical queries
6. Display execution summary

**Total execution time**: ~10-12 minutes

### Step 3: Monitor Execution

**Glue Console**:
```bash
# Open Glue console
aws glue get-job-runs --job-name raw-to-stage-job --max-results 5
```

**CloudWatch Logs**:
```bash
# View Glue job logs
aws logs tail /aws-glue/jobs/output --follow
```

**Redshift Query Monitoring**:
```bash
# Connect to Redshift
psql -h $(terraform output -raw redshift_endpoint | cut -d: -f1) \
     -U admin \
     -d analytics \
     -p 5439

# Check table row counts
SELECT
  'dim_customers' AS table_name, COUNT(*) AS row_count
FROM dim_customers
UNION ALL
SELECT 'dim_products', COUNT(*) FROM dim_products
UNION ALL
SELECT 'fact_transactions', COUNT(*) FROM fact_transactions;
```

Expected output:
```
     table_name     | row_count
--------------------+-----------
 dim_customers      |     10000
 dim_products       |      1000
 fact_transactions  |     50000
```

## Verification

### Data Quality Checks

```sql
-- Check for duplicate customers
SELECT customer_id, COUNT(*)
FROM dim_customers
WHERE is_current = TRUE
GROUP BY customer_id
HAVING COUNT(*) > 1;
-- Should return 0 rows

-- Check for orphaned transactions
SELECT COUNT(*)
FROM fact_transactions f
LEFT JOIN dim_customers c ON f.customer_sk = c.customer_sk
WHERE c.customer_sk IS NULL;
-- Should return 0

-- Check date range
SELECT
  MIN(order_timestamp) AS earliest_order,
  MAX(order_timestamp) AS latest_order,
  COUNT(DISTINCT DATE(order_timestamp)) AS days_with_orders
FROM fact_transactions;
```

### Analytics Query Test

```sql
-- Run sample LTV analysis
\i sql/analytics/customer_ltv.sql

-- Run sales analysis
\i sql/analytics/sales_analysis.sql

-- Run product recommendations
\i sql/analytics/product_recommendations.sql
```

All queries should complete successfully and return results.

### Performance Baseline

```sql
-- Test query performance
EXPLAIN
SELECT
  c.customer_name,
  p.product_name,
  SUM(f.net_amount) AS total_spent
FROM fact_transactions f
JOIN dim_customers c ON f.customer_sk = c.customer_sk
JOIN dim_products p ON f.product_sk = p.product_sk
WHERE c.is_current = TRUE
  AND p.is_current = TRUE
GROUP BY 1, 2
ORDER BY 3 DESC
LIMIT 10;
```

Review the query plan for:
- Distribution key usage
- Sort key usage
- Network traffic (should be minimal)

## Cost Management

### Daily Operations

**Start working** (resume Redshift):
```bash
./scripts/start.sh
```

**Finish working** (pause Redshift):
```bash
./scripts/stop.sh
```

**Check cost estimate**:
```bash
./scripts/status.sh
```

### Automated Schedules (Optional)

Set up cron jobs to automatically pause/resume Redshift:

```bash
# Edit crontab
crontab -e

# Add these lines:
# Stop Redshift at 6 PM on weekdays
0 18 * * 1-5 /path/to/project/scripts/stop.sh

# Start Redshift at 9 AM on weekdays
0 9 * * 1-5 /path/to/project/scripts/start.sh
```

### Cost Monitoring

**AWS Cost Explorer**:
```bash
# Get month-to-date costs
aws ce get-cost-and-usage \
  --time-period Start=2024-01-01,End=2024-01-31 \
  --granularity MONTHLY \
  --metrics "UnblendedCost" \
  --filter file://cost-filter.json
```

**Create cost-filter.json**:
```json
{
  "Tags": {
    "Key": "Project",
    "Values": ["data-engineering-portfolio"]
  }
}
```

## Troubleshooting

### Issue: Terraform Apply Fails

**Error**: `Error creating Redshift Cluster: InsufficientClusterCapacity`

**Solution**:
1. Try different availability zone in `terraform/modules/redshift/main.tf`
2. Or try different instance type (dc2.large vs ra3.xlplus)
3. Or try different region

**Error**: `Error: error getting S3 Bucket location: NoSuchBucket`

**Solution**:
1. Run `terraform destroy` to clean up partial state
2. Ensure S3 bucket names are globally unique
3. Update `S3_BUCKET_PREFIX` in `.env` file
4. Re-run `./scripts/deploy.sh dev`

### Issue: Glue Job Fails

**Error**: `Command failed with exit code 1`

**Solution**:
1. Check CloudWatch logs:
   ```bash
   aws logs tail /aws-glue/jobs/output --follow
   ```
2. Verify Glue job has S3 read permissions
3. Check if data files exist in S3 raw zone
4. Validate CSV format (headers, encoding)

**Error**: `Schema mismatch`

**Solution**:
1. Re-run Glue crawler to update catalog
2. Drop and recreate tables in Redshift
3. Regenerate sample data with correct schema

### Issue: Cannot Connect to Redshift

**Error**: `connection timed out`

**Solution**:
1. Verify security group allows your IP:
   ```bash
   # Get your public IP
   curl -s http://checkip.amazonaws.com

   # Update security group
   aws ec2 authorize-security-group-ingress \
     --group-id sg-xxxxx \
     --protocol tcp \
     --port 5439 \
     --cidr YOUR_IP/32
   ```
2. Check Redshift is in "available" state
3. Verify VPC routing and NAT gateway

**Error**: `FATAL: password authentication failed`

**Solution**:
1. Reset Redshift master password:
   ```bash
   aws redshift modify-cluster \
     --cluster-identifier redshift-cluster-dev \
     --master-user-password 'NewSecurePassword123!'
   ```
2. Update `.env` file with new password
3. Wait 2-3 minutes for change to apply

### Issue: High AWS Costs

**Symptom**: Unexpected charges

**Diagnosis**:
```bash
# Check running resources
./scripts/status.sh

# Check Redshift status
aws redshift describe-clusters --query 'Clusters[*].[ClusterIdentifier,ClusterStatus]'

# Check EMR clusters
aws emr list-clusters --active
```

**Solution**:
1. Pause Redshift: `./scripts/stop.sh`
2. Terminate any running EMR clusters
3. Delete old S3 data: `aws s3 rm s3://bucket/raw/ --recursive`
4. Set up billing alerts in AWS Billing Console

### Issue: Sample Data Not Loading

**Error**: `No files found in S3`

**Solution**:
1. Verify data generation completed:
   ```bash
   ls -lh /tmp/sample_data/
   ```
2. Check S3 upload:
   ```bash
   aws s3 ls s3://de-portfolio-${AWS_ACCOUNT_ID}-raw/customers/
   ```
3. Re-run data generator:
   ```bash
   python python/data_generators/customers.py
   ```

### Getting Help

**Check logs**:
- Terraform: `terraform.log`
- Glue: CloudWatch Logs `/aws-glue/jobs/`
- Redshift: System tables (`stl_load_errors`, `stl_error`)

**Common commands**:
```bash
# Re-run specific Terraform module
cd terraform
terraform apply -target=module.redshift

# Manually trigger Glue job
aws glue start-job-run --job-name raw-to-stage-job

# Redshift query history
SELECT query, TRIM(querytxt), starttime
FROM stl_query
ORDER BY starttime DESC
LIMIT 10;
```

## Next Steps

1. **Customize Data**: Modify data generators in [`python/data_generators/`](../python/data_generators/)
2. **Add Analytics**: Create new SQL queries in [`sql/analytics/`](../sql/analytics/)
3. **Extend Pipeline**: Add new Glue jobs for additional transformations
4. **Connect BI Tools**: Set up Power BI or Tableau connections
5. **Implement CI/CD**: Configure GitHub Actions workflows

## Related Documentation

- [Architecture Overview](architecture.md)
- [Pipeline Flow Details](pipeline_flow.md)
- [API Documentation](api/)
- [Project README](../README.md)

## References

- [AWS Redshift Best Practices](https://docs.aws.amazon.com/redshift/latest/dg/best-practices.html)
- [AWS Glue ETL Programming](https://docs.aws.amazon.com/glue/latest/dg/aws-glue-programming.html)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
