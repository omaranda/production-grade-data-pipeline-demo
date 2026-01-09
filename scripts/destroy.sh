#!/usr/bin/env bash

##############################################################################
# Destroy Script - Tear down all infrastructure
# WARNING: This will delete all resources and data!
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

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Load environment variables
if [ -f ".env" ]; then
    export $(cat .env | grep -v '^#' | xargs)
fi

REGION="${AWS_REGION:-us-east-1}"
ENVIRONMENT="${1:-dev}"

echo "=========================================="
echo "  ⚠️  DESTROY INFRASTRUCTURE  ⚠️"
echo "=========================================="
echo ""
log_error "This will permanently delete all resources!"
log_warn "Environment: $ENVIRONMENT"
echo ""
log_warn "The following will be deleted:"
echo "  - All S3 buckets and data"
echo "  - Redshift cluster and databases"
echo "  - Glue databases, jobs, and crawlers"
echo "  - Lambda functions"
echo "  - CloudWatch logs and dashboards"
echo "  - IAM roles and policies"
echo ""
read -p "Type 'destroy-$ENVIRONMENT' to confirm: " CONFIRM

if [ "$CONFIRM" != "destroy-$ENVIRONMENT" ]; then
    log_info "Destruction cancelled"
    exit 0
fi

echo ""
log_warn "Final confirmation required"
read -p "Are you absolutely sure? This cannot be undone! (yes/no): " FINAL_CONFIRM

if [ "$FINAL_CONFIRM" != "yes" ]; then
    log_info "Destruction cancelled"
    exit 0
fi

echo ""
log_info "Beginning infrastructure destruction..."

# Empty S3 buckets first (required before deletion)
log_info "Emptying S3 buckets..."
cd terraform
S3_RAW_BUCKET=$(terraform output -raw s3_raw_bucket 2>/dev/null || echo "")
S3_STAGE_BUCKET=$(terraform output -raw s3_stage_bucket 2>/dev/null || echo "")
S3_CURATED_BUCKET=$(terraform output -raw s3_curated_bucket 2>/dev/null || echo "")
cd ..

if [ -n "$S3_RAW_BUCKET" ]; then
    log_info "Emptying $S3_RAW_BUCKET..."
    aws s3 rm s3://"$S3_RAW_BUCKET" --recursive --region "$REGION" 2>/dev/null || true
fi

if [ -n "$S3_STAGE_BUCKET" ]; then
    log_info "Emptying $S3_STAGE_BUCKET..."
    aws s3 rm s3://"$S3_STAGE_BUCKET" --recursive --region "$REGION" 2>/dev/null || true
fi

if [ -n "$S3_CURATED_BUCKET" ]; then
    log_info "Emptying $S3_CURATED_BUCKET..."
    aws s3 rm s3://"$S3_CURATED_BUCKET" --recursive --region "$REGION" 2>/dev/null || true
fi

# Run Terraform destroy
log_info "Running Terraform destroy..."
cd terraform

terraform destroy \
    -var-file="environments/${ENVIRONMENT}.tfvars" \
    -auto-approve

cd ..

# Clean up local state files
log_info "Cleaning up local files..."
rm -rf terraform/.terraform
rm -f terraform/*.tfstate*
rm -rf data/

log_info "Local cleanup complete ✓"

echo ""
echo "=========================================="
log_info "Infrastructure destroyed successfully"
echo "=========================================="
echo ""
log_warn "All resources have been deleted"
log_info "You can re-deploy by running: ./scripts/deploy.sh $ENVIRONMENT"
echo ""
