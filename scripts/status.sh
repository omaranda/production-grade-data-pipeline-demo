#!/usr/bin/env bash

##############################################################################
# Status Script - Check status of all AWS resources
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

# Load environment variables
if [ -f ".env" ]; then
    export $(cat .env | grep -v '^#' | xargs)
fi

CLUSTER_ID="${REDSHIFT_CLUSTER_ID:-de-portfolio-cluster}"
REGION="${AWS_REGION:-us-east-1}"
PROJECT_NAME="${PROJECT_NAME:-data-engineering-portfolio}"

echo "=========================================="
echo "  Infrastructure Status"
echo "=========================================="
echo ""

# S3 Buckets
echo "S3 Buckets:"
echo "----------"
S3_BUCKETS=$(aws s3 ls | grep "${PROJECT_NAME}" | awk '{print $3}' || echo "")

if [ -n "$S3_BUCKETS" ]; then
    while IFS= read -r bucket; do
        SIZE=$(aws s3 ls s3://"$bucket" --recursive --summarize 2>/dev/null | grep "Total Size" | awk '{print $3}' || echo "0")
        COUNT=$(aws s3 ls s3://"$bucket" --recursive --summarize 2>/dev/null | grep "Total Objects" | awk '{print $3}' || echo "0")

        # Convert size to human readable
        if [ "$SIZE" -gt 1073741824 ]; then
            SIZE_HR="$(echo "scale=2; $SIZE / 1073741824" | bc)GB"
        elif [ "$SIZE" -gt 1048576 ]; then
            SIZE_HR="$(echo "scale=2; $SIZE / 1048576" | bc)MB"
        elif [ "$SIZE" -gt 1024 ]; then
            SIZE_HR="$(echo "scale=2; $SIZE / 1024" | bc)KB"
        else
            SIZE_HR="${SIZE}B"
        fi

        echo "  ✓ $bucket"
        echo "    Size: $SIZE_HR | Objects: $COUNT"
    done <<< "$S3_BUCKETS"
else
    echo "  No buckets found"
fi
echo ""

# Redshift Cluster
echo "Redshift Cluster:"
echo "----------------"
CLUSTER_INFO=$(aws redshift describe-clusters \
    --cluster-identifier "$CLUSTER_ID" \
    --region "$REGION" \
    --query 'Clusters[0].[ClusterStatus,NodeType,NumberOfNodes,Endpoint.Address]' \
    --output text 2>/dev/null || echo "not_found")

if [ "$CLUSTER_INFO" != "not_found" ]; then
    STATUS=$(echo "$CLUSTER_INFO" | awk '{print $1}')
    NODE_TYPE=$(echo "$CLUSTER_INFO" | awk '{print $2}')
    NODE_COUNT=$(echo "$CLUSTER_INFO" | awk '{print $3}')
    ENDPOINT=$(echo "$CLUSTER_INFO" | awk '{print $4}')

    if [ "$STATUS" == "available" ]; then
        echo "  ✓ Status: ${GREEN}RUNNING${NC}"
        echo "    Endpoint: $ENDPOINT:5439"
    elif [ "$STATUS" == "paused" ]; then
        echo "  ⏸  Status: ${YELLOW}PAUSED${NC}"
    else
        echo "  Status: $STATUS"
    fi
    echo "    Type: $NODE_TYPE | Nodes: $NODE_COUNT"
else
    echo "  Cluster not found"
fi
echo ""

# Glue Database and Jobs
echo "Glue Resources:"
echo "--------------"
GLUE_DB="${GLUE_DATABASE:-de_analytics}"
DB_EXISTS=$(aws glue get-database --name "$GLUE_DB" --region "$REGION" 2>/dev/null && echo "yes" || echo "no")

if [ "$DB_EXISTS" == "yes" ]; then
    echo "  ✓ Database: $GLUE_DB"

    # List Glue jobs
    GLUE_JOBS=$(aws glue list-jobs --region "$REGION" --query "JobNames[]" --output text 2>/dev/null || echo "")
    if [ -n "$GLUE_JOBS" ]; then
        for job in $GLUE_JOBS; do
            # Get last run status
            LAST_RUN=$(aws glue get-job-runs --job-name "$job" --region "$REGION" --max-results 1 \
                --query 'JobRuns[0].[JobRunState,StartedOn]' --output text 2>/dev/null || echo "")

            if [ -n "$LAST_RUN" ]; then
                STATE=$(echo "$LAST_RUN" | awk '{print $1}')
                TIMESTAMP=$(echo "$LAST_RUN" | awk '{print $2}')

                if [ "$STATE" == "SUCCEEDED" ]; then
                    echo "    ✓ $job: ${GREEN}$STATE${NC} ($(date -d "$TIMESTAMP" '+%Y-%m-%d %H:%M' 2>/dev/null || echo "$TIMESTAMP"))"
                elif [ "$STATE" == "FAILED" ]; then
                    echo "    ✗ $job: ${RED}$STATE${NC} ($(date -d "$TIMESTAMP" '+%Y-%m-%d %H:%M' 2>/dev/null || echo "$TIMESTAMP"))"
                else
                    echo "    • $job: $STATE"
                fi
            else
                echo "    • $job: Never run"
            fi
        done
    else
        echo "    No Glue jobs found"
    fi
else
    echo "  Database not found"
fi
echo ""

# EMR Clusters
echo "EMR Clusters:"
echo "------------"
EMR_CLUSTERS=$(aws emr list-clusters --region "$REGION" --active \
    --query 'Clusters[*].[Id,Name,Status.State]' --output text 2>/dev/null || echo "")

if [ -n "$EMR_CLUSTERS" ]; then
    while IFS=$'\t' read -r cluster_id cluster_name state; do
        echo "  ✓ $cluster_name ($cluster_id): $state"
    done <<< "$EMR_CLUSTERS"
else
    echo "  No active EMR clusters"
fi
echo ""

# Cost Estimate
echo "Estimated Monthly Cost:"
echo "----------------------"
REDSHIFT_STATUS=$(echo "$CLUSTER_INFO" | awk '{print $1}')
if [ "$REDSHIFT_STATUS" == "available" ]; then
    echo "  Redshift (running 24/7): ~\$180/month"
    echo "  Redshift (8hrs/day):     ~\$60/month"
elif [ "$REDSHIFT_STATUS" == "paused" ]; then
    echo "  Redshift (paused):       \$0/month"
fi
echo "  S3 Storage (100GB):      ~\$2.30/month"
echo "  Glue (10 DPU-hrs/day):   ~\$140/month"
echo "  Lambda (1M invocations): ~\$0.20/month"
echo "  Data Transfer:           ~\$5-20/month"
echo ""

if [ "$REDSHIFT_STATUS" == "available" ]; then
    log_warn "Redshift is currently running. Run './scripts/stop.sh' to pause and save costs"
else
    log_info "Redshift is paused. Run './scripts/start.sh' to resume when needed"
fi
echo ""
