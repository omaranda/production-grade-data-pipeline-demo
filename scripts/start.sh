#!/usr/bin/env bash

##############################################################################
# Start Script - Resume AWS resources (Redshift cluster)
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
echo "  Starting AWS Resources"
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
    log_error "Redshift cluster '$CLUSTER_ID' not found"
    log_info "Deploy infrastructure first: ./scripts/deploy.sh dev"
    exit 1
fi

if [ "$CLUSTER_STATUS" == "available" ]; then
    log_info "Redshift cluster is already running ✓"
    ENDPOINT=$(aws redshift describe-clusters \
        --cluster-identifier "$CLUSTER_ID" \
        --region "$REGION" \
        --query 'Clusters[0].Endpoint.Address' \
        --output text)
    echo ""
    echo "Connection Information:"
    echo "  Endpoint: $ENDPOINT"
    echo "  Port:     5439"
    echo "  Database: ${REDSHIFT_DATABASE:-analytics}"
    echo ""
    log_warn "Estimated cost: ~\$0.25/hour (~\$6/day)"
elif [ "$CLUSTER_STATUS" == "paused" ]; then
    log_info "Resuming Redshift cluster..."
    aws redshift resume-cluster \
        --cluster-identifier "$CLUSTER_ID" \
        --region "$REGION" >/dev/null

    log_info "Waiting for cluster to become available (this may take 2-3 minutes)..."

    # Wait for cluster to be available
    while true; do
        STATUS=$(aws redshift describe-clusters \
            --cluster-identifier "$CLUSTER_ID" \
            --region "$REGION" \
            --query 'Clusters[0].ClusterStatus' \
            --output text)

        if [ "$STATUS" == "available" ]; then
            break
        fi

        echo -n "."
        sleep 10
    done

    echo ""
    log_info "Redshift cluster is now available ✓"

    ENDPOINT=$(aws redshift describe-clusters \
        --cluster-identifier "$CLUSTER_ID" \
        --region "$REGION" \
        --query 'Clusters[0].Endpoint.Address' \
        --output text)

    echo ""
    echo "Connection Information:"
    echo "  Endpoint: $ENDPOINT"
    echo "  Port:     5439"
    echo "  Database: ${REDSHIFT_DATABASE:-analytics}"
    echo ""
    log_warn "Estimated cost: ~\$0.25/hour (~\$6/day)"
else
    log_warn "Cluster is in '$CLUSTER_STATUS' state"
    log_info "Wait for the cluster to reach a stable state"
fi

echo ""
log_info "To stop resources and save costs, run: ./scripts/stop.sh"
echo ""
