#!/usr/bin/env bash

##############################################################################
# Load Sample Data Script - Generate or download sample datasets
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
BLUE='\033[0;34m'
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

log_step() {
    echo -e "${BLUE}==>${NC} $1"
}

# Load environment variables
if [ -f ".env" ]; then
    export $(cat .env | grep -v '^#' | xargs)
fi

REGION="${AWS_REGION:-us-east-1}"

# Default record counts
CUSTOMERS=${1:-10000}
PRODUCTS=${2:-500}
TRANSACTIONS=${3:-50000}

echo "=========================================="
echo "  Generating Sample Data"
echo "=========================================="
echo ""
echo "Configuration:"
echo "  Customers:    $CUSTOMERS"
echo "  Products:     $PRODUCTS"
echo "  Transactions: $TRANSACTIONS"
echo ""

# Activate virtual environment if not already activated
if [ -z "$VIRTUAL_ENV" ]; then
    if [ -d "venv" ]; then
        log_info "Activating virtual environment..."
        source venv/bin/activate
    else
        log_error "Virtual environment not found. Run ./scripts/install.sh first"
        exit 1
    fi
fi

# Create local data directory
mkdir -p data/raw/{customers,products,transactions}
log_info "Created local data directories ✓"

# Generate customer data
log_step "Generating customer data..."
if [ -f "python/data_generators/customers.py" ]; then
    python python/data_generators/customers.py \
        --records "$CUSTOMERS" \
        --output data/raw/customers/
    log_info "Generated $CUSTOMERS customers ✓"
else
    log_error "Customer generator not found at python/data_generators/customers.py"
    exit 1
fi

# Generate product data
log_step "Generating product data..."
if [ -f "python/data_generators/products.py" ]; then
    python python/data_generators/products.py \
        --records "$PRODUCTS" \
        --output data/raw/products/
    log_info "Generated $PRODUCTS products ✓"
else
    log_error "Product generator not found at python/data_generators/products.py"
    exit 1
fi

# Generate transaction data
log_step "Generating transaction data..."
if [ -f "python/data_generators/transactions.py" ]; then
    python python/data_generators/transactions.py \
        --records "$TRANSACTIONS" \
        --output data/raw/transactions/
    log_info "Generated $TRANSACTIONS transactions ✓"
else
    log_error "Transaction generator not found at python/data_generators/transactions.py"
    exit 1
fi

# Upload to S3
log_step "Uploading data to S3..."
S3_RAW_BUCKET=$(cd terraform && terraform output -raw s3_raw_bucket 2>/dev/null || echo "")

if [ -n "$S3_RAW_BUCKET" ]; then
    # Upload with date partitioning
    CURRENT_DATE=$(date +%Y-%m-%d)

    aws s3 sync data/raw/customers/ \
        s3://"$S3_RAW_BUCKET"/raw/customers/date="$CURRENT_DATE"/ \
        --region "$REGION"
    log_info "Uploaded customers to S3 ✓"

    aws s3 sync data/raw/products/ \
        s3://"$S3_RAW_BUCKET"/raw/products/date="$CURRENT_DATE"/ \
        --region "$REGION"
    log_info "Uploaded products to S3 ✓"

    aws s3 sync data/raw/transactions/ \
        s3://"$S3_RAW_BUCKET"/raw/transactions/date="$CURRENT_DATE"/ \
        --region "$REGION"
    log_info "Uploaded transactions to S3 ✓"
else
    log_error "S3 bucket not found. Deploy infrastructure first: ./scripts/deploy.sh dev"
    exit 1
fi

# Trigger Glue crawlers to update catalog
log_step "Updating Glue Data Catalog..."
CRAWLER_NAME="de-portfolio-raw-crawler"
CRAWLER_EXISTS=$(aws glue get-crawler --name "$CRAWLER_NAME" --region "$REGION" 2>/dev/null && echo "yes" || echo "no")

if [ "$CRAWLER_EXISTS" == "yes" ]; then
    aws glue start-crawler --name "$CRAWLER_NAME" --region "$REGION" 2>/dev/null || log_warn "Crawler already running"
    log_info "Crawler started. It will update the catalog in a few minutes ✓"
else
    log_warn "Crawler not found. Tables will be created manually or via Glue job."
fi

echo ""
echo "=========================================="
log_info "Sample data loaded successfully!"
echo "=========================================="
echo ""
log_info "Data Statistics:"
echo "  Customers:    $(find data/raw/customers -type f | wc -l | tr -d ' ') file(s)"
echo "  Products:     $(find data/raw/products -type f | wc -l | tr -d ' ') file(s)"
echo "  Transactions: $(find data/raw/transactions -type f | wc -l | tr -d ' ') file(s)"
echo ""
log_info "S3 Location:"
echo "  s3://$S3_RAW_BUCKET/raw/"
echo ""
log_info "Next steps:"
echo "  1. Run './scripts/run_pipeline.sh' to process the data"
echo "  2. Run './scripts/status.sh' to check Glue crawler status"
echo ""
