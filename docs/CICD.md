# CI/CD Pipeline Documentation

## Overview

This document describes the complete CI/CD implementation for the Production-Grade Data Pipeline project. The CI/CD system is designed to ensure code quality, automate testing, and streamline deployments across multiple AWS services.

## Table of Contents

- [Architecture Overview](#architecture-overview)
- [GitHub Actions Workflows](#github-actions-workflows)
- [AWS CodePipeline](#aws-codepipeline)
- [Setup Instructions](#setup-instructions)
- [Deployment Process](#deployment-process)
- [Secrets Management](#secrets-management)
- [Troubleshooting](#troubleshooting)
- [Best Practices](#best-practices)

## Architecture Overview

The CI/CD pipeline consists of two complementary systems:

1. **GitHub Actions** - Primary CI/CD platform for testing, security scanning, and deployments
2. **AWS CodePipeline** - Alternative AWS-native deployment pipeline

### Pipeline Stages

```
┌─────────────┐
│   Source    │  GitHub Repository
└──────┬──────┘
       │
       v
┌─────────────┐
│   CI Tests  │  Linting, Unit Tests, Integration Tests
└──────┬──────┘
       │
       v
┌─────────────┐
│  Security   │  Bandit, Semgrep, Secret Scanning
└──────┬──────┘
       │
       v
┌─────────────┐
│  Build      │  Package Lambda/Glue/EMR artifacts
└──────┬──────┘
       │
       v
┌─────────────┐
│  Deploy Dev │  Automatic deployment to dev
└──────┬──────┘
       │
       v
┌─────────────┐
│  Approval   │  Manual approval for staging
└──────┬──────┘
       │
       v
┌─────────────┐
│Deploy Stage │  Deployment to staging environment
└──────┬──────┘
       │
       v
┌─────────────┐
│  Approval   │  Manual approval for production
└──────┬──────┘
       │
       v
┌─────────────┐
│ Deploy Prod │  Production deployment with rollback
└─────────────┘
```

## GitHub Actions Workflows

### 1. CI Workflow ([ci.yml](.github/workflows/ci.yml))

**Trigger:** Push to main/develop, Pull Requests

**Jobs:**
- **Code Quality Checks**
  - Black formatting validation
  - Flake8 linting
  - Pylint analysis
  - MyPy type checking

- **Unit Tests**
  - Pytest with coverage reporting
  - Coverage upload to Codecov
  - HTML coverage reports as artifacts

- **Integration Tests**
  - Integration tests with mocked AWS services (moto)
  - Separate coverage tracking

- **SQL Validation**
  - SQLFluff linting for all SQL files
  - SQL syntax validation

- **Dependency Security**
  - Safety checks for known vulnerabilities

### 2. Security Workflow ([security.yml](.github/workflows/security.yml))

**Trigger:** Push, Pull Requests, Weekly schedule (Mondays at 9 AM UTC)

**Jobs:**
- **Bandit Security Scan** - Python security issues
- **Semgrep SAST** - Static application security testing
- **TruffleHog** - Secret detection in code and history
- **pip-audit** - Python dependency vulnerability scanning
- **tfsec** - Terraform security scanning
- **Checkov** - Infrastructure as Code security
- **Trivy** - Container image vulnerability scanning

### 3. Terraform Deployment ([terraform-deploy.yml](.github/workflows/terraform-deploy.yml))

**Trigger:** Push to main (terraform/** changes), Manual workflow dispatch

**Environments:** dev, staging, prod

**Jobs:**
- **Terraform Validation**
  - Format check
  - Init and validate

- **Terraform Plan** (per environment)
  - Plan with environment-specific tfvars
  - Upload plan artifacts
  - Comment plan on PR

- **Terraform Apply** (per environment)
  - Apply with auto-approve
  - Output terraform outputs as artifacts

**Features:**
- Separate state buckets per environment
- Manual approval required for production
- Plan artifacts stored for review

### 4. Lambda Deployment ([deploy-lambda.yml](.github/workflows/deploy-lambda.yml))

**Trigger:** Push to main (python/**, ingestion/** changes), Manual dispatch

**Environments:** dev, staging, prod

**Functions Deployed:**
- api-ingestion
- s3-event-processor
- data-validator
- metadata-extractor

**Jobs:**
- **Build Lambda Package**
  - Install dependencies
  - Package Python modules
  - Create deployment zip

- **Deploy Lambda** (per environment)
  - Update function code
  - Update environment variables
  - Test invocation

**Production Features:**
- Version publishing
- Alias management (live alias)
- Smoke tests after deployment

### 5. Glue Jobs Deployment ([deploy-glue.yml](.github/workflows/deploy-glue.yml))

**Trigger:** Push to main (etl/glue_jobs/** changes), Manual dispatch

**Jobs Deployed:**
- raw-to-stage
- stage-to-curated
- dimension-loader
- fact-loader

**Jobs:**
- **Package Glue Jobs**
  - Build Python library package
  - Wheel dependencies
  - Copy job scripts

- **Deploy Glue Jobs** (per environment)
  - Upload to S3
  - Update Glue job definitions
  - Test run with dry-run flag

### 6. EMR Jobs Deployment ([deploy-emr.yml](.github/workflows/deploy-emr.yml))

**Trigger:** Push to main (etl/emr_jobs/** changes), Manual dispatch

**Jobs:**
- **Package EMR Jobs**
  - Package Python modules
  - Create bootstrap script
  - Prepare Spark job scripts

- **Deploy EMR Jobs** (per environment)
  - Upload to S3
  - Validate cluster configuration

- **Run EMR Test Job** (optional)
  - Create transient EMR cluster
  - Execute test job
  - Auto-terminate after completion

### 7. SQL Deployment ([sql-deployment.yml](.github/workflows/sql-deployment.yml))

**Trigger:** Push to main (sql/** changes), Pull Requests, Manual dispatch

**Deployment Types:** DDL, DML, Analytics, All

**Jobs:**
- **SQL Validation**
  - Syntax checking
  - Security scanning (injection patterns, hard-coded credentials)
  - Dangerous operation detection

- **Deploy SQL** (per environment)
  - Retrieve Redshift credentials from Secrets Manager
  - Execute DDL scripts in order
  - Execute DML scripts
  - Deploy analytics views
  - Run ANALYZE for optimization

**Production Safety:**
- Database backup before deployment
- Transaction rollback capability
- Manual approval checkpoint

### 8. Release Management ([release.yml](.github/workflows/release.yml))

**Trigger:** Push tags (v*.*.*), Manual dispatch with version input

**Jobs:**
- **Validate Release**
  - Version format validation
  - Duplicate version check
  - Changelog generation

- **Full Test Suite**
  - All tests with coverage
  - Code quality checks

- **Build Release Artifacts**
  - Lambda packages
  - Glue packages
  - EMR packages
  - Source tarball
  - SHA256 checksums

- **Create GitHub Release**
  - Auto-generated release notes
  - Attach all artifacts
  - Tag creation

- **Deploy to Staging**
  - Automatic staging deployment

## AWS CodePipeline

### Alternative AWS-Native Pipeline

For organizations preferring AWS-native tools, an AWS CodePipeline configuration is provided.

**Components:**
- **CodePipeline** - Orchestration
- **CodeBuild** - Build and test execution
- **S3** - Artifact storage
- **SNS** - Approval notifications

**Configuration Files:**
- [buildspec-test.yml](.aws-codepipeline/buildspec-test.yml) - Test execution
- [buildspec-deploy.yml](.aws-codepipeline/buildspec-deploy.yml) - Deployment
- [pipeline-config.json](.aws-codepipeline/pipeline-config.json) - Pipeline definition

**Setup:**
```bash
# Create CodePipeline from configuration
aws codepipeline create-pipeline --cli-input-json file://.aws-codepipeline/pipeline-config.json

# Create CodeBuild projects
aws codebuild create-project --cli-input-json file://.aws-codepipeline/codebuild-test.json
aws codebuild create-project --cli-input-json file://.aws-codepipeline/codebuild-deploy.json
```

## Setup Instructions

### Prerequisites

1. **GitHub Repository Secrets**

Required secrets for all environments (dev, staging, prod):

```
AWS_ACCESS_KEY_ID_DEV
AWS_SECRET_ACCESS_KEY_DEV
AWS_ACCESS_KEY_ID_STAGING
AWS_SECRET_ACCESS_KEY_STAGING
AWS_ACCESS_KEY_ID_PROD
AWS_SECRET_ACCESS_KEY_PROD

TF_STATE_BUCKET_DEV
TF_STATE_BUCKET_STAGING
TF_STATE_BUCKET_PROD

GLUE_SCRIPTS_BUCKET_DEV
GLUE_SCRIPTS_BUCKET_STAGING
GLUE_SCRIPTS_BUCKET_PROD

EMR_SCRIPTS_BUCKET_DEV
EMR_SCRIPTS_BUCKET_STAGING
EMR_SCRIPTS_BUCKET_PROD

REDSHIFT_SECRET_NAME_DEV
REDSHIFT_SECRET_NAME_STAGING
REDSHIFT_SECRET_NAME_PROD

EMR_KEY_PAIR
EMR_SUBNET_ID_DEV
```

2. **AWS Infrastructure**

Ensure the following resources exist:
- S3 buckets for Terraform state
- S3 buckets for Glue scripts
- S3 buckets for EMR scripts
- Secrets Manager secrets for Redshift credentials
- IAM roles for Lambda, Glue, EMR
- VPC and subnets for EMR

3. **GitHub Environments**

Configure three environments in GitHub:
- **dev** - No approval required
- **staging** - Optional approval
- **prod** - Required approval (configure reviewers)

### Initial Setup Steps

1. **Configure GitHub Secrets**
```bash
# Add secrets via GitHub CLI
gh secret set AWS_ACCESS_KEY_ID_DEV --body "YOUR_ACCESS_KEY"
gh secret set AWS_SECRET_ACCESS_KEY_DEV --body "YOUR_SECRET_KEY"
# Repeat for all required secrets
```

2. **Configure GitHub Environments**
```bash
# Via GitHub UI: Settings > Environments
# Create: dev, staging, prod
# For prod: Add required reviewers
```

3. **Update Configuration Files**

Edit [.aws-codepipeline/pipeline-config.json](.aws-codepipeline/pipeline-config.json):
- Replace `ACCOUNT_ID` with your AWS account ID
- Update bucket names
- Set GitHub owner and repo

4. **Enable Workflows**

Workflows are enabled by default on push. For manual execution:
```bash
# Via GitHub CLI
gh workflow run ci.yml
gh workflow run terraform-deploy.yml -f environment=dev -f action=plan
```

## Deployment Process

### Automatic Deployments

**Dev Environment:**
- Triggered automatically on push to `main` branch
- No approval required
- All components deployed

**Workflow:**
```
Push to main → CI Tests → Security Scan → Build → Deploy to Dev
```

### Manual Deployments

**Staging/Production:**
```bash
# Deploy infrastructure
gh workflow run terraform-deploy.yml \
  -f environment=prod \
  -f action=apply

# Deploy Lambda functions
gh workflow run deploy-lambda.yml \
  -f environment=prod \
  -f function_name=api-ingestion

# Deploy Glue jobs
gh workflow run deploy-glue.yml \
  -f environment=prod \
  -f job_name=raw-to-stage

# Deploy EMR jobs
gh workflow run deploy-emr.yml \
  -f environment=prod \
  -f action=deploy

# Deploy SQL
gh workflow run sql-deployment.yml \
  -f environment=prod \
  -f deployment_type=all
```

### Release Process

1. **Create Release**
```bash
# Automatic via tag
git tag -a v1.0.0 -m "Release v1.0.0"
git push origin v1.0.0

# Or via workflow dispatch
gh workflow run release.yml -f version=1.0.0 -f release_type=minor
```

2. **Review Release**
- Check GitHub release page
- Verify artifacts
- Review changelog

3. **Deploy to Staging**
- Automatic after release creation
- Monitor deployment status

4. **Approve Production**
- Review staging results
- Approve production deployment
- Monitor production deployment

### Rollback Procedures

**Lambda Functions:**
```bash
# Update alias to previous version
aws lambda update-alias \
  --function-name data-pipeline-api-ingestion-prod \
  --name live \
  --function-version $PREVIOUS_VERSION
```

**Glue Jobs:**
```bash
# Restore from backup
aws s3 cp s3://glue-scripts-prod/backups/TIMESTAMP/job.py \
  s3://glue-scripts-prod/scripts/job.py

aws glue update-job --job-name job-name --job-update ...
```

**Terraform:**
```bash
# Revert to previous state
cd terraform
terraform plan -var-file="environments/prod.tfvars"
terraform apply -var-file="environments/prod.tfvars"
```

## Secrets Management

### GitHub Secrets

Secrets are stored in GitHub at repository or environment level.

**Organization-level Secrets** (shared across repos):
- AWS credentials for shared services
- Notification tokens (Slack, email)

**Repository Secrets** (project-specific):
- AWS credentials per environment
- Bucket names
- Database credentials references

**Environment Secrets** (environment-specific):
- Production-specific credentials
- API keys for production services

### AWS Secrets Manager

Runtime secrets stored in AWS Secrets Manager:

```bash
# Store Redshift credentials
aws secretsmanager create-secret \
  --name redshift/prod/credentials \
  --secret-string '{
    "host": "cluster.region.redshift.amazonaws.com",
    "port": 5439,
    "dbname": "analytics",
    "username": "admin",
    "password": "SecurePassword123!"
  }'

# Retrieve in workflow
SECRET_JSON=$(aws secretsmanager get-secret-value \
  --secret-id redshift/prod/credentials \
  --query SecretString \
  --output text)
```

### Best Practices

1. **Never commit secrets** - Use `.gitignore` to exclude sensitive files
2. **Rotate regularly** - Update AWS access keys quarterly
3. **Use IAM roles** - Prefer AssumeRole over static credentials
4. **Least privilege** - Grant minimum required permissions
5. **Audit access** - Review who has access to secrets

## Troubleshooting

### Common Issues

#### 1. Workflow Fails on Dependency Installation

**Error:** `ERROR: Could not find a version that satisfies the requirement`

**Solution:**
```bash
# Update requirements.txt with compatible versions
pip freeze > requirements.txt

# Or specify compatible versions
pip install 'package>=1.0,<2.0'
```

#### 2. AWS Credentials Invalid

**Error:** `An error occurred (InvalidAccessKeyId) when calling...`

**Solution:**
- Verify secrets are correctly set in GitHub
- Check IAM user has required permissions
- Ensure credentials haven't expired

#### 3. Terraform State Lock

**Error:** `Error locking state: state is locked`

**Solution:**
```bash
# Force unlock (use with caution)
terraform force-unlock LOCK_ID

# Or wait for automatic timeout (usually 10 minutes)
```

#### 4. Lambda Deployment Package Too Large

**Error:** `RequestEntityTooLargeException`

**Solution:**
- Use Lambda Layers for large dependencies
- Exclude unnecessary files from package
- Use S3 for deployment packages >50MB

#### 5. Glue Job Fails

**Error:** `Job run failed with error: module not found`

**Solution:**
- Verify python-libs.zip uploaded to S3
- Check --extra-py-files argument in job definition
- Ensure dependencies compatible with Glue Python version

### Debug Commands

```bash
# Check GitHub Actions status
gh run list --workflow=ci.yml

# View workflow logs
gh run view RUN_ID --log

# Check AWS CodeBuild logs
aws codebuild batch-get-builds --ids BUILD_ID

# View CloudWatch logs for Lambda
aws logs tail /aws/lambda/function-name --follow

# Check Glue job run details
aws glue get-job-run --job-name job-name --run-id run-id
```

## Best Practices

### Code Quality

1. **Run tests locally before push**
```bash
pytest tests/ -v
black python/ etl/ tests/
flake8 python/ etl/ tests/
```

2. **Use pre-commit hooks**
```bash
# Install pre-commit
pip install pre-commit

# Setup hooks
pre-commit install

# Hooks will run automatically on git commit
```

3. **Keep dependencies updated**
```bash
pip list --outdated
pip install --upgrade package-name
```

### Deployment

1. **Test in dev first** - Always validate in dev before staging
2. **Use feature branches** - Don't commit directly to main
3. **Review PR checks** - Ensure all checks pass before merge
4. **Monitor deployments** - Watch CloudWatch logs during deployment
5. **Gradual rollouts** - Deploy to one function/job at a time for large changes

### Security

1. **Regular scans** - Security workflow runs weekly automatically
2. **Review SARIF reports** - Check GitHub Security tab
3. **Update dependencies** - Apply security patches promptly
4. **Least privilege** - Minimize IAM permissions
5. **Enable MFA** - Require MFA for production approvals

### Cost Optimization

1. **Pause Redshift clusters** in non-production environments
2. **Use transient EMR clusters** - Auto-terminate after job completion
3. **Optimize Lambda memory** - Right-size based on metrics
4. **Enable S3 lifecycle policies** - Archive old artifacts
5. **Monitor with AWS Cost Explorer** - Set up budget alerts

## Monitoring and Alerts

### GitHub Actions Monitoring

- **Status badges** - Add to README.md
- **Email notifications** - Configure in GitHub settings
- **Slack integration** - Use GitHub Actions Slack app

### AWS Monitoring

- **CloudWatch Dashboards** - Visualize pipeline metrics
- **CloudWatch Alarms** - Alert on failures
- **AWS Chatbot** - Slack notifications for CodePipeline

**Example CloudWatch Alarm:**
```bash
aws cloudwatch put-metric-alarm \
  --alarm-name lambda-deployment-failures \
  --alarm-description "Alert on Lambda deployment failures" \
  --metric-name Errors \
  --namespace AWS/Lambda \
  --statistic Sum \
  --period 300 \
  --threshold 1 \
  --comparison-operator GreaterThanThreshold \
  --evaluation-periods 1 \
  --alarm-actions arn:aws:sns:us-east-1:ACCOUNT:alerts
```

## Additional Resources

- [GitHub Actions Documentation](https://docs.github.com/en/actions)
- [AWS CodePipeline User Guide](https://docs.aws.amazon.com/codepipeline/)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [Project Architecture Documentation](./ARCHITECTURE.md)
- [Deployment Runbooks](./runbooks/)

## Contributing

When adding new workflows or modifying CI/CD:

1. Test changes in a feature branch
2. Update this documentation
3. Add workflow status badges to README
4. Update secrets documentation if new secrets required
5. Create PR with clear description of changes

## Support

For issues with CI/CD:
1. Check [Troubleshooting](#troubleshooting) section
2. Review workflow logs in GitHub Actions
3. Check AWS service health dashboard
4. Contact DevOps team or create GitHub issue

---

**Last Updated:** 2026-01-09
**Maintained By:** DevOps Team
