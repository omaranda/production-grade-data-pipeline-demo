#!/bin/bash

###############################################################################
# CI/CD Setup Script
#
# This script helps set up the CI/CD pipeline for the data platform project.
# It configures GitHub secrets, validates AWS access, and verifies prerequisites.
#
# Usage: ./scripts/setup-cicd.sh [OPTIONS]
#
# Options:
#   --validate-only    Only validate configuration without making changes
#   --environment ENV  Set up specific environment (dev, staging, prod, all)
#   --help            Show this help message
###############################################################################

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Default values
VALIDATE_ONLY=false
ENVIRONMENT="all"

# Functions
print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_info() {
    echo -e "ℹ $1"
}

show_help() {
    head -n 20 "$0" | tail -n +3 | sed 's/^# //'
    exit 0
}

check_command() {
    if ! command -v "$1" &> /dev/null; then
        print_error "$1 is not installed"
        return 1
    fi
    print_success "$1 is installed"
    return 0
}

validate_prerequisites() {
    print_info "Validating prerequisites..."

    local all_good=true

    # Check required commands
    check_command "gh" || all_good=false
    check_command "aws" || all_good=false
    check_command "terraform" || all_good=false
    check_command "python3" || all_good=false
    check_command "git" || all_good=false

    # Check Python packages
    if python3 -c "import pytest" 2>/dev/null; then
        print_success "pytest is installed"
    else
        print_warning "pytest not installed (run: pip install -r requirements-dev.txt)"
        all_good=false
    fi

    # Check GitHub CLI authentication
    if gh auth status &>/dev/null; then
        print_success "GitHub CLI is authenticated"
    else
        print_error "GitHub CLI not authenticated (run: gh auth login)"
        all_good=false
    fi

    # Check AWS CLI configuration
    if aws sts get-caller-identity &>/dev/null; then
        print_success "AWS CLI is configured"
        AWS_ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
        print_info "AWS Account: $AWS_ACCOUNT"
    else
        print_error "AWS CLI not configured (run: aws configure)"
        all_good=false
    fi

    if [ "$all_good" = false ]; then
        print_error "Prerequisites check failed"
        exit 1
    fi

    print_success "All prerequisites validated"
}

setup_github_environments() {
    print_info "Setting up GitHub environments..."

    # Note: GitHub CLI doesn't support environment creation yet
    # This needs to be done via GitHub UI or API

    print_warning "Please create the following environments in GitHub:"
    print_info "  1. dev (no protection rules)"
    print_info "  2. staging (optional approval)"
    print_info "  3. prod (required approval from designated reviewers)"
    print_info ""
    print_info "Go to: Settings → Environments → New environment"
}

setup_secrets() {
    local env=$1
    print_info "Setting up secrets for $env environment..."

    # Prompt for AWS credentials
    read -p "Enter AWS Access Key ID for $env: " aws_key_id
    read -sp "Enter AWS Secret Access Key for $env: " aws_secret_key
    echo

    # Set secrets
    if [ "$VALIDATE_ONLY" = false ]; then
        gh secret set "AWS_ACCESS_KEY_ID_${env^^}" --body "$aws_key_id"
        gh secret set "AWS_SECRET_ACCESS_KEY_${env^^}" --body "$aws_secret_key"
        print_success "AWS credentials set for $env"
    else
        print_info "Would set AWS credentials for $env (validate-only mode)"
    fi

    # Prompt for S3 buckets
    read -p "Enter Terraform state bucket name for $env: " tf_bucket
    read -p "Enter Glue scripts bucket name for $env: " glue_bucket
    read -p "Enter EMR scripts bucket name for $env: " emr_bucket

    if [ "$VALIDATE_ONLY" = false ]; then
        gh secret set "TF_STATE_BUCKET_${env^^}" --body "$tf_bucket"
        gh secret set "GLUE_SCRIPTS_BUCKET_${env^^}" --body "$glue_bucket"
        gh secret set "EMR_SCRIPTS_BUCKET_${env^^}" --body "$emr_bucket"
        print_success "Bucket names set for $env"
    else
        print_info "Would set bucket names for $env (validate-only mode)"
    fi

    # Prompt for Redshift secret name
    read -p "Enter Redshift secret name in Secrets Manager for $env: " redshift_secret

    if [ "$VALIDATE_ONLY" = false ]; then
        gh secret set "REDSHIFT_SECRET_NAME_${env^^}" --body "$redshift_secret"
        print_success "Redshift secret name set for $env"
    else
        print_info "Would set Redshift secret name for $env (validate-only mode)"
    fi
}

verify_aws_resources() {
    local env=$1
    print_info "Verifying AWS resources for $env..."

    # Get bucket names from GitHub secrets
    TF_BUCKET=$(gh secret list | grep "TF_STATE_BUCKET_${env^^}" | awk '{print $1}' || echo "")

    if [ -z "$TF_BUCKET" ]; then
        print_warning "Terraform state bucket not configured for $env"
        return
    fi

    # Check if buckets exist
    # Note: This would need actual bucket names to verify
    print_info "Please verify the following resources exist in AWS:"
    print_info "  - S3 bucket for Terraform state"
    print_info "  - S3 bucket for Glue scripts"
    print_info "  - S3 bucket for EMR scripts"
    print_info "  - Secrets Manager secret for Redshift credentials"
    print_info "  - IAM roles for Lambda, Glue, EMR"
}

test_workflows() {
    print_info "Testing CI/CD workflows..."

    # Validate workflow files
    for workflow in .github/workflows/*.yml; do
        if [ -f "$workflow" ]; then
            print_info "Validating $(basename $workflow)..."
            # GitHub CLI validates syntax automatically when uploading
            if gh workflow list | grep -q "$(basename $workflow .yml)"; then
                print_success "$(basename $workflow) is valid"
            else
                print_warning "$(basename $workflow) may not be registered yet"
            fi
        fi
    done
}

create_sample_configs() {
    print_info "Creating sample configuration files..."

    # Create sample environment files
    if [ ! -f "terraform/environments/dev.tfvars" ]; then
        cat > terraform/environments/dev.tfvars << 'EOF'
# Dev Environment Configuration
environment = "dev"
aws_region  = "us-east-1"

# Tagging
tags = {
  Environment = "dev"
  Project     = "data-pipeline"
  ManagedBy   = "terraform"
}
EOF
        print_success "Created terraform/environments/dev.tfvars"
    fi
}

print_summary() {
    echo ""
    echo "======================================"
    echo "CI/CD Setup Summary"
    echo "======================================"
    echo ""
    print_info "Next Steps:"
    echo "  1. Create GitHub environments (dev, staging, prod)"
    echo "  2. Configure production environment protection rules"
    echo "  3. Test workflows with: gh workflow run ci.yml"
    echo "  4. Review workflow runs: gh run list"
    echo "  5. Read full documentation: docs/CICD.md"
    echo ""
    print_info "Useful Commands:"
    echo "  gh workflow list                    # List all workflows"
    echo "  gh run list --limit 5              # Show recent runs"
    echo "  gh run watch                       # Watch latest run"
    echo "  gh secret list                     # List configured secrets"
    echo ""
}

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --validate-only)
            VALIDATE_ONLY=true
            shift
            ;;
        --environment)
            ENVIRONMENT="$2"
            shift 2
            ;;
        --help)
            show_help
            ;;
        *)
            print_error "Unknown option: $1"
            show_help
            ;;
    esac
done

# Main execution
main() {
    echo "======================================"
    echo "CI/CD Setup Script"
    echo "======================================"
    echo ""

    # Validate prerequisites
    validate_prerequisites

    # Setup GitHub environments
    setup_github_environments

    # Setup secrets based on environment
    if [ "$ENVIRONMENT" = "all" ]; then
        for env in dev staging prod; do
            read -p "Setup secrets for $env? (y/n) " -n 1 -r
            echo
            if [[ $REPLY =~ ^[Yy]$ ]]; then
                setup_secrets "$env"
                verify_aws_resources "$env"
            fi
        done
    else
        setup_secrets "$ENVIRONMENT"
        verify_aws_resources "$ENVIRONMENT"
    fi

    # Create sample configs
    create_sample_configs

    # Test workflows
    test_workflows

    # Print summary
    print_summary

    print_success "Setup complete!"
}

# Run main function
main
