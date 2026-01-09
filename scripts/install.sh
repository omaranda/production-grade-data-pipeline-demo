#!/usr/bin/env bash

##############################################################################
# Installation Script for Data Engineering Portfolio Project
# Checks dependencies, sets up Python environment, validates AWS credentials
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
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Print header
echo "=========================================="
echo "  Data Engineering Portfolio Setup"
echo "=========================================="
echo ""

# Check Python 3.11+
log_info "Checking Python version..."
if command_exists python3; then
    PYTHON_VERSION=$(python3 --version | awk '{print $2}')
    PYTHON_MAJOR=$(echo $PYTHON_VERSION | cut -d. -f1)
    PYTHON_MINOR=$(echo $PYTHON_VERSION | cut -d. -f2)

    if [ "$PYTHON_MAJOR" -eq 3 ] && [ "$PYTHON_MINOR" -ge 11 ]; then
        log_info "Python $PYTHON_VERSION found ✓"
    else
        log_error "Python 3.11+ required. Found Python $PYTHON_VERSION"
        log_info "Install Python 3.11+ and try again"
        exit 1
    fi
else
    log_error "Python 3 not found"
    log_info "Install Python 3.11+ from https://www.python.org/downloads/"
    exit 1
fi

# Check Terraform
log_info "Checking Terraform..."
if command_exists terraform; then
    TERRAFORM_VERSION=$(terraform version | head -n1 | awk '{print $2}')
    log_info "Terraform $TERRAFORM_VERSION found ✓"
else
    log_error "Terraform not found"
    log_info "Install Terraform:"
    if [[ "$OSTYPE" == "darwin"* ]]; then
        log_info "  brew install terraform"
    elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
        log_info "  Visit: https://developer.hashicorp.com/terraform/install"
    fi
    exit 1
fi

# Check AWS CLI
log_info "Checking AWS CLI..."
if command_exists aws; then
    AWS_VERSION=$(aws --version | awk '{print $1}')
    log_info "$AWS_VERSION found ✓"
else
    log_error "AWS CLI not found"
    log_info "Install AWS CLI:"
    if [[ "$OSTYPE" == "darwin"* ]]; then
        log_info "  brew install awscli"
    elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
        log_info "  Visit: https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html"
    fi
    exit 1
fi

# Check AWS credentials
log_info "Checking AWS credentials..."
if aws sts get-caller-identity >/dev/null 2>&1; then
    AWS_ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
    AWS_USER=$(aws sts get-caller-identity --query Arn --output text | cut -d'/' -f2)
    log_info "AWS credentials configured ✓"
    log_info "Account: $AWS_ACCOUNT"
    log_info "User/Role: $AWS_USER"
else
    log_error "AWS credentials not configured"
    log_info "Run: aws configure"
    exit 1
fi

# Check/Create Python virtual environment
log_info "Setting up Python virtual environment..."
if [ ! -d "venv" ]; then
    log_info "Creating virtual environment..."
    python3 -m venv venv
    log_info "Virtual environment created ✓"
else
    log_info "Virtual environment already exists ✓"
fi

# Activate virtual environment
log_info "Activating virtual environment..."
source venv/bin/activate

# Upgrade pip
log_info "Upgrading pip..."
pip install --upgrade pip setuptools wheel >/dev/null 2>&1

# Install Python dependencies
log_info "Installing Python dependencies..."
if [ -f "requirements.txt" ]; then
    pip install -r requirements.txt >/dev/null 2>&1
    log_info "Production dependencies installed ✓"
else
    log_warn "requirements.txt not found"
fi

if [ -f "requirements-dev.txt" ]; then
    pip install -r requirements-dev.txt >/dev/null 2>&1
    log_info "Development dependencies installed ✓"
else
    log_warn "requirements-dev.txt not found"
fi

# Create .env file if not exists
if [ ! -f ".env" ]; then
    log_info "Creating .env file from template..."
    cat > .env <<EOF
# AWS Configuration
AWS_REGION=us-east-1
AWS_PROFILE=default

# Project Configuration
PROJECT_NAME=data-engineering-portfolio
ENVIRONMENT=dev

# S3 Configuration
S3_BUCKET_PREFIX=de-portfolio

# Redshift Configuration (will be populated after deployment)
REDSHIFT_CLUSTER_ID=de-portfolio-cluster
REDSHIFT_DATABASE=analytics
REDSHIFT_USER=admin
REDSHIFT_PASSWORD=

# Glue Configuration
GLUE_DATABASE=de_analytics

# Monitoring
ALERT_EMAIL=
EOF
    log_info ".env file created ✓"
    log_warn "Please update .env file with your configuration"
else
    log_info ".env file already exists ✓"
fi

# Check psql (PostgreSQL client) - optional but recommended
if command_exists psql; then
    PSQL_VERSION=$(psql --version | awk '{print $3}')
    log_info "PostgreSQL client $PSQL_VERSION found ✓"
else
    log_warn "PostgreSQL client (psql) not found"
    log_info "Install for Redshift connectivity:"
    if [[ "$OSTYPE" == "darwin"* ]]; then
        log_info "  brew install postgresql"
    elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
        log_info "  apt-get install postgresql-client (Debian/Ubuntu)"
    fi
fi

echo ""
echo "=========================================="
log_info "Installation completed successfully!"
echo "=========================================="
echo ""
log_info "Next steps:"
echo "  1. Review and update .env file"
echo "  2. Run 'source venv/bin/activate' to activate Python environment"
echo "  3. Run './scripts/deploy.sh dev' to deploy infrastructure"
echo ""
