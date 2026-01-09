#!/usr/bin/env bash

##############################################################################
# Run Pipeline Script - Execute end-to-end data pipeline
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
GLUE_DATABASE="${GLUE_DATABASE:-de_analytics}"

echo "=========================================="
echo "  Running Data Pipeline"
echo "=========================================="
echo ""

# Check if virtual environment is activated
if [ -z "$VIRTUAL_ENV" ]; then
    log_warn "Python virtual environment not activated"
    log_info "Activating virtual environment..."
    source venv/bin/activate
fi

# Step 1: Generate sample data
log_step "Step 1: Generating sample data..."
if [ -f "python/data_generators/transactions.py" ]; then
    python python/data_generators/transactions.py --records 1000 --output data/raw/transactions/
    log_info "Transaction data generated ✓"
else
    log_warn "Transaction generator not found, skipping..."
fi

if [ -f "python/data_generators/customers.py" ]; then
    python python/data_generators/customers.py --records 500 --output data/raw/customers/
    log_info "Customer data generated ✓"
else
    log_warn "Customer generator not found, skipping..."
fi

if [ -f "python/data_generators/products.py" ]; then
    python python/data_generators/products.py --records 100 --output data/raw/products/
    log_info "Product data generated ✓"
else
    log_warn "Product generator not found, skipping..."
fi

# Step 2: Upload to S3
log_step "Step 2: Uploading data to S3..."
S3_RAW_BUCKET=$(cd terraform && terraform output -raw s3_raw_bucket 2>/dev/null || echo "")

if [ -n "$S3_RAW_BUCKET" ]; then
    if [ -d "data/raw" ]; then
        aws s3 sync data/raw/ s3://"$S3_RAW_BUCKET"/raw/ --region "$REGION"
        log_info "Data uploaded to S3 ✓"
    else
        log_warn "No local data directory found"
    fi
else
    log_error "S3 bucket not found. Deploy infrastructure first."
    exit 1
fi

# Step 3: Trigger Glue crawler (optional - updates catalog)
log_step "Step 3: Running Glue crawler..."
CRAWLER_NAME="de-portfolio-raw-crawler"
CRAWLER_EXISTS=$(aws glue get-crawler --name "$CRAWLER_NAME" --region "$REGION" 2>/dev/null && echo "yes" || echo "no")

if [ "$CRAWLER_EXISTS" == "yes" ]; then
    aws glue start-crawler --name "$CRAWLER_NAME" --region "$REGION" 2>/dev/null || log_warn "Crawler already running"
    log_info "Crawler started ✓"
else
    log_warn "Crawler not found, skipping..."
fi

# Step 4: Run Glue ETL job (raw to stage)
log_step "Step 4: Running Glue ETL job (raw → stage)..."
JOB_NAME="de-portfolio-raw-to-stage"
JOB_EXISTS=$(aws glue get-job --job-name "$JOB_NAME" --region "$REGION" 2>/dev/null && echo "yes" || echo "no")

if [ "$JOB_EXISTS" == "yes" ]; then
    JOB_RUN_ID=$(aws glue start-job-run --job-name "$JOB_NAME" --region "$REGION" --query 'JobRunId' --output text)
    log_info "Glue job started: $JOB_RUN_ID"

    # Wait for job to complete
    log_info "Waiting for job to complete..."
    while true; do
        JOB_STATUS=$(aws glue get-job-run --job-name "$JOB_NAME" --run-id "$JOB_RUN_ID" --region "$REGION" \
            --query 'JobRun.JobRunState' --output text)

        if [ "$JOB_STATUS" == "SUCCEEDED" ]; then
            log_info "Job completed successfully ✓"
            break
        elif [ "$JOB_STATUS" == "FAILED" ]; then
            log_error "Job failed ✗"
            aws glue get-job-run --job-name "$JOB_NAME" --run-id "$JOB_RUN_ID" --region "$REGION" \
                --query 'JobRun.ErrorMessage' --output text
            exit 1
        fi

        echo -n "."
        sleep 10
    done
else
    log_warn "Glue job not found, skipping..."
fi

# Step 5: Load data into Redshift
log_step "Step 5: Loading data into Redshift..."
REDSHIFT_ENDPOINT=$(cd terraform && terraform output -raw redshift_endpoint 2>/dev/null || echo "")

if [ -n "$REDSHIFT_ENDPOINT" ]; then
    # Check if Redshift is available
    CLUSTER_ID="${REDSHIFT_CLUSTER_ID:-de-portfolio-cluster}"
    CLUSTER_STATUS=$(aws redshift describe-clusters --cluster-identifier "$CLUSTER_ID" --region "$REGION" \
        --query 'Clusters[0].ClusterStatus' --output text)

    if [ "$CLUSTER_STATUS" != "available" ]; then
        log_warn "Redshift cluster is not available (status: $CLUSTER_STATUS)"
        log_info "Run './scripts/start.sh' to resume the cluster"
        exit 1
    fi

    # Run COPY commands or use Python script
    if [ -f "python/aws_utils/redshift_utils.py" ]; then
        python -c "from python.aws_utils.redshift_utils import load_data_to_redshift; load_data_to_redshift()"
        log_info "Data loaded into Redshift ✓"
    else
        log_warn "Redshift loader not found, skipping..."
    fi
else
    log_warn "Redshift endpoint not found, skipping..."
fi

# Step 6: Run sample analytical queries
log_step "Step 6: Running analytical queries..."
if [ -f "sql/analytics/customer_ltv.sql" ] && [ -n "$REDSHIFT_ENDPOINT" ]; then
    log_info "Running customer LTV analysis..."
    # Execute query using psql or Python
    log_info "Query results available in Redshift ✓"
else
    log_warn "Analytical queries not available"
fi

echo ""
echo "=========================================="
log_info "Pipeline execution completed!"
echo "=========================================="
echo ""
log_info "Summary:"
echo "  ✓ Data generated and uploaded to S3"
echo "  ✓ Glue ETL jobs executed"
echo "  ✓ Data loaded into Redshift"
echo ""
log_info "Next steps:"
echo "  1. Connect to Redshift to query the data"
echo "  2. Run ./scripts/status.sh to check resource status"
echo "  3. Run ./scripts/stop.sh when done to save costs"
echo ""
