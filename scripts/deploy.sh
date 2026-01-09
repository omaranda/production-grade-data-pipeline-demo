#!/usr/bin/env bash

##############################################################################
# Deployment Script for Data Engineering Portfolio Project
# Deploys infrastructure using Terraform and initializes resources
#
# Copyright 2024 Omar Miranda
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
##############################################################################

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_step() {
    echo -e "${BLUE}==>${NC} $1"
}

# Check if environment argument provided
if [ -z "$1" ]; then
    log_error "Usage: ./scripts/deploy.sh <environment>"
    log_info "Example: ./scripts/deploy.sh dev"
    log_info "Available environments: dev, prod"
    exit 1
fi

ENVIRONMENT=$1

# Validate environment
if [ "$ENVIRONMENT" != "dev" ] && [ "$ENVIRONMENT" != "prod" ]; then
    log_error "Invalid environment: $ENVIRONMENT"
    log_info "Available environments: dev, prod"
    exit 1
fi

echo "=========================================="
echo "  Deploying Infrastructure"
echo "  Environment: $ENVIRONMENT"
echo "=========================================="
echo ""

# Load environment variables
if [ -f ".env" ]; then
    log_info "Loading environment variables from .env"
    export $(cat .env | grep -v '^#' | xargs)
fi

# Check Terraform installation
if ! command -v terraform &> /dev/null; then
    log_error "Terraform not found. Please run ./scripts/install.sh first"
    exit 1
fi

# Navigate to Terraform directory
cd terraform

log_step "Initializing Terraform..."
terraform init

log_step "Validating Terraform configuration..."
terraform validate

log_step "Planning infrastructure changes..."
terraform plan \
    -var-file="environments/${ENVIRONMENT}.tfvars" \
    -out="tfplan-${ENVIRONMENT}"

echo ""
log_warn "Review the plan above carefully"
read -p "Do you want to apply these changes? (yes/no): " CONFIRM

if [ "$CONFIRM" != "yes" ]; then
    log_info "Deployment cancelled"
    rm -f "tfplan-${ENVIRONMENT}"
    exit 0
fi

log_step "Applying Terraform changes..."
terraform apply "tfplan-${ENVIRONMENT}"

rm -f "tfplan-${ENVIRONMENT}"

# Extract outputs
log_step "Extracting infrastructure outputs..."
S3_RAW_BUCKET=$(terraform output -raw s3_raw_bucket 2>/dev/null || echo "")
S3_STAGE_BUCKET=$(terraform output -raw s3_stage_bucket 2>/dev/null || echo "")
S3_CURATED_BUCKET=$(terraform output -raw s3_curated_bucket 2>/dev/null || echo "")
REDSHIFT_ENDPOINT=$(terraform output -raw redshift_endpoint 2>/dev/null || echo "")
GLUE_DATABASE=$(terraform output -raw glue_database_name 2>/dev/null || echo "")

cd ..

echo ""
echo "=========================================="
log_info "Deployment completed successfully!"
echo "=========================================="
echo ""

# Display resource information
if [ -n "$S3_RAW_BUCKET" ]; then
    echo "S3 Buckets:"
    echo "  Raw:     s3://$S3_RAW_BUCKET"
    echo "  Stage:   s3://$S3_STAGE_BUCKET"
    echo "  Curated: s3://$S3_CURATED_BUCKET"
    echo ""
fi

if [ -n "$REDSHIFT_ENDPOINT" ]; then
    echo "Redshift:"
    echo "  Endpoint: $REDSHIFT_ENDPOINT"
    echo "  Database: ${REDSHIFT_DATABASE:-analytics}"
    echo "  User:     ${REDSHIFT_USER:-admin}"
    echo ""
fi

if [ -n "$GLUE_DATABASE" ]; then
    echo "Glue:"
    echo "  Database: $GLUE_DATABASE"
    echo ""
fi

log_info "Next steps:"
echo "  1. Run './scripts/status.sh' to check resource status"
echo "  2. Run './scripts/load_sample_data.sh' to generate sample data"
echo "  3. Run './scripts/run_pipeline.sh' to execute the data pipeline"
echo ""
log_warn "Remember to run './scripts/stop.sh' when done to pause resources and save costs"
echo ""
