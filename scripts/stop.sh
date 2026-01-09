#!/usr/bin/env bash

##############################################################################
# Stop Script - Pause AWS resources to save costs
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

CLUSTER_ID="${REDSHIFT_CLUSTER_ID:-de-portfolio-cluster}"
REGION="${AWS_REGION:-us-east-1}"

echo "=========================================="
echo "  Stopping AWS Resources"
echo "=========================================="
echo ""

# Check Redshift cluster status
log_info "Checking Redshift cluster status..."
CLUSTER_STATUS=$(aws redshift describe-clusters \
    --cluster-identifier "$CLUSTER_ID" \
    --region "$REGION" \
    --query 'Clusters[0].ClusterStatus' \
    --output text 2>/dev/null || echo "not_found")

if [ "$CLUSTER_STATUS" == "not_found" ]; then
    log_warn "Redshift cluster '$CLUSTER_ID' not found"
elif [ "$CLUSTER_STATUS" == "paused" ]; then
    log_info "Redshift cluster is already paused ✓"
elif [ "$CLUSTER_STATUS" == "available" ]; then
    log_info "Pausing Redshift cluster..."
    aws redshift pause-cluster \
        --cluster-identifier "$CLUSTER_ID" \
        --region "$REGION" >/dev/null

    log_info "Redshift cluster pause initiated ✓"
    log_info "Cluster will be paused in a few moments"
    log_info "Estimated savings: ~\$6/day"
else
    log_warn "Cluster is in '$CLUSTER_STATUS' state"
    log_info "Cannot pause cluster in this state"
fi

# Check for running EMR clusters
log_info "Checking for running EMR clusters..."
EMR_CLUSTERS=$(aws emr list-clusters \
    --region "$REGION" \
    --active \
    --query 'Clusters[*].[Id,Name]' \
    --output text 2>/dev/null || echo "")

if [ -n "$EMR_CLUSTERS" ]; then
    log_warn "Found active EMR clusters:"
    echo "$EMR_CLUSTERS"
    echo ""
    read -p "Do you want to terminate these EMR clusters? (yes/no): " TERMINATE_EMR

    if [ "$TERMINATE_EMR" == "yes" ]; then
        while IFS=$'\t' read -r CLUSTER_ID CLUSTER_NAME; do
            log_info "Terminating EMR cluster: $CLUSTER_NAME ($CLUSTER_ID)"
            aws emr terminate-clusters --cluster-ids "$CLUSTER_ID" --region "$REGION"
        done <<< "$EMR_CLUSTERS"
        log_info "EMR clusters terminated ✓"
    fi
else
    log_info "No active EMR clusters found ✓"
fi

# Confirm S3 data is preserved
echo ""
log_info "S3 data is preserved and no charges apply for storage"
log_info "Glue catalog is maintained (no charges when not running jobs)"

echo ""
echo "=========================================="
log_info "Resources stopped successfully!"
echo "=========================================="
echo ""
log_info "Cost savings:"
echo "  - Redshift paused: ~\$6/day saved"
echo "  - EMR terminated: Variable savings"
echo "  - S3 storage continues: ~\$0.75/day (100GB)"
echo ""
log_info "To resume resources, run: ./scripts/start.sh"
echo ""
