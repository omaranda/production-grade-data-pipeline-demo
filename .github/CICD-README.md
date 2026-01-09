# CI/CD Implementation

[![CI](https://github.com/YOUR_USERNAME/production-grade-data-pipeline-demo/workflows/CI%20-%20Test%20and%20Lint/badge.svg)](https://github.com/YOUR_USERNAME/production-grade-data-pipeline-demo/actions/workflows/ci.yml)
[![Security](https://github.com/YOUR_USERNAME/production-grade-data-pipeline-demo/workflows/Security%20Scanning/badge.svg)](https://github.com/YOUR_USERNAME/production-grade-data-pipeline-demo/actions/workflows/security.yml)
[![Deploy Lambda](https://github.com/YOUR_USERNAME/production-grade-data-pipeline-demo/workflows/Deploy%20Lambda%20Functions/badge.svg)](https://github.com/YOUR_USERNAME/production-grade-data-pipeline-demo/actions/workflows/deploy-lambda.yml)

## Overview

This directory contains the complete CI/CD implementation for the Production-Grade Data Pipeline project. The implementation includes automated testing, security scanning, and deployment pipelines for all components.

## What's Included

### GitHub Actions Workflows (`.github/workflows/`)

| Workflow | Purpose | Trigger |
|----------|---------|---------|
| **ci.yml** | Code quality, testing, and validation | Push, PR |
| **security.yml** | Security scanning (SAST, secrets, dependencies) | Push, PR, Weekly |
| **terraform-deploy.yml** | Infrastructure deployment | Push (terraform/**), Manual |
| **deploy-lambda.yml** | Lambda function deployment | Push (python/**), Manual |
| **deploy-glue.yml** | Glue job deployment | Push (etl/glue_jobs/**), Manual |
| **deploy-emr.yml** | EMR job deployment | Push (etl/emr_jobs/**), Manual |
| **sql-deployment.yml** | SQL deployment to Redshift | Push (sql/**), Manual |
| **release.yml** | Release management and artifact creation | Tag push, Manual |

### Configuration Files

| File | Purpose |
|------|---------|
| `.flake8` | Python linting configuration |
| `.pylintrc` | Pylint analysis configuration |
| `.sqlfluff` | SQL linting configuration |
| `pytest.ini` | Pytest test configuration |

### AWS CodePipeline (`.aws-codepipeline/`)

Alternative AWS-native CI/CD implementation:
- `buildspec-test.yml` - CodeBuild test specification
- `buildspec-deploy.yml` - CodeBuild deployment specification
- `pipeline-config.json` - CodePipeline configuration

### Documentation (`docs/`)

- **[CICD.md](../docs/CICD.md)** - Complete CI/CD documentation
- **[CICD-QUICK-REFERENCE.md](../docs/CICD-QUICK-REFERENCE.md)** - Quick reference guide

### Scripts (`scripts/`)

- **setup-cicd.sh** - Interactive setup script for CI/CD configuration

## Quick Start

### 1. Prerequisites

```bash
# Install required tools
brew install gh aws-cli terraform

# Authenticate GitHub CLI
gh auth login

# Configure AWS CLI
aws configure
```

### 2. Run Setup Script

```bash
# Interactive setup
./scripts/setup-cicd.sh

# Validate only (no changes)
./scripts/setup-cicd.sh --validate-only

# Setup specific environment
./scripts/setup-cicd.sh --environment dev
```

### 3. Configure GitHub Secrets

Required secrets for each environment (dev, staging, prod):

```bash
gh secret set AWS_ACCESS_KEY_ID_DEV
gh secret set AWS_SECRET_ACCESS_KEY_DEV
gh secret set TF_STATE_BUCKET_DEV
gh secret set GLUE_SCRIPTS_BUCKET_DEV
gh secret set EMR_SCRIPTS_BUCKET_DEV
gh secret set REDSHIFT_SECRET_NAME_DEV
# Repeat for staging and prod
```

### 4. Create GitHub Environments

Via GitHub UI: `Settings → Environments → New environment`

- **dev** - No protection rules
- **staging** - Optional approval
- **prod** - Required approval (add reviewers)

### 5. Test Workflows

```bash
# Run CI workflow
gh workflow run ci.yml

# Deploy to dev
gh workflow run deploy-lambda.yml -f environment=dev

# View results
gh run list --limit 5
```

## Architecture

### CI/CD Pipeline Flow

```
┌──────────────┐
│  Developer   │
│  Commits     │
└──────┬───────┘
       │
       ▼
┌──────────────┐
│   GitHub     │  ◄─── Version Control
│  Repository  │
└──────┬───────┘
       │
       ▼
┌──────────────┐
│   CI Tests   │  ◄─── Automated Testing
│   • Unit     │       • Code Quality
│   • Integ    │       • Security Scan
│   • SQL      │
└──────┬───────┘
       │
       ▼
┌──────────────┐
│    Build     │  ◄─── Package Artifacts
│  Artifacts   │       • Lambda Zips
│              │       • Glue Scripts
│              │       • EMR Jobs
└──────┬───────┘
       │
       ├─────────────┬──────────────┬──────────────┐
       │             │              │              │
       ▼             ▼              ▼              ▼
┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐
│   Dev    │  │ Staging  │  │   Prod   │  │ Release  │
│  Deploy  │  │  Deploy  │  │  Deploy  │  │ Artifacts│
│ (Auto)   │  │(Approval)│  │(Approval)│  │  (Tags)  │
└──────────┘  └──────────┘  └──────────┘  └──────────┘
```

### Multi-Environment Strategy

| Environment | Deployment | Approval | Purpose |
|-------------|------------|----------|---------|
| **Dev** | Automatic on push to main | None | Rapid iteration, testing |
| **Staging** | Manual trigger | Optional | Pre-production validation |
| **Production** | Manual trigger | Required | Live production workloads |

## Features

### ✅ Continuous Integration

- **Automated Testing**
  - Unit tests with pytest
  - Integration tests with mocked AWS services
  - SQL validation and linting
  - 80%+ code coverage target

- **Code Quality**
  - Black formatting enforcement
  - Flake8 linting
  - Pylint analysis
  - MyPy type checking

### 🔒 Security

- **SAST Scanning**
  - Bandit for Python security issues
  - Semgrep for code patterns
  - TruffleHog for secrets detection

- **Dependency Scanning**
  - pip-audit for Python vulnerabilities
  - Safety for known security issues
  - Automatic alerts for CVEs

- **Infrastructure Security**
  - tfsec for Terraform
  - Checkov for IaC compliance
  - Trivy for container scanning

### 🚀 Continuous Deployment

- **Infrastructure as Code**
  - Terraform validation and deployment
  - Separate state per environment
  - Plan preview on PRs

- **Application Deployment**
  - Lambda functions with versioning
  - Glue jobs with S3 uploads
  - EMR jobs with bootstrap scripts
  - SQL scripts with transaction safety

- **Progressive Rollouts**
  - Dev → Staging → Production flow
  - Manual approval gates
  - Automated rollback capability

### 📊 Monitoring & Reporting

- **Test Reports**
  - JUnit XML format
  - Coverage reports (HTML, XML)
  - Artifact retention (30-90 days)

- **Deployment Tracking**
  - GitHub release notes
  - Deployment artifacts
  - Version checksums

## Workflow Details

### CI Workflow

**Runs on:** Every push and PR

**Steps:**
1. Code quality checks (Black, Flake8, Pylint, MyPy)
2. Unit tests with coverage
3. Integration tests
4. SQL validation
5. Dependency security check

**Artifacts:**
- Coverage reports (HTML)
- Test results (JUnit XML)

### Security Workflow

**Runs on:** Push, PR, Weekly schedule

**Steps:**
1. Bandit security scan
2. Semgrep SAST analysis
3. Secret detection with TruffleHog
4. Dependency vulnerability scan
5. Terraform security scan
6. Docker image scanning

**Outputs:**
- SARIF reports
- Security findings

### Deployment Workflows

**Common Pattern:**
1. Package artifacts
2. Upload to S3
3. Update AWS service (Lambda/Glue/EMR)
4. Run smoke tests
5. Verify deployment

**Environment-Specific:**
- Dev: Auto-deploy, test invocation
- Staging: Manual trigger, validation
- Prod: Manual trigger + approval, versioning, smoke tests

### Release Workflow

**Runs on:** Version tag push (v*.*.*)

**Steps:**
1. Validate version format
2. Run full test suite
3. Build all deployment packages
4. Create GitHub release
5. Upload artifacts
6. Deploy to staging
7. Notify team

## Usage Examples

### Running Workflows

```bash
# CI tests
gh workflow run ci.yml

# Deploy specific Lambda function to prod
gh workflow run deploy-lambda.yml \
  -f environment=prod \
  -f function_name=api-ingestion

# Deploy all Glue jobs to dev
gh workflow run deploy-glue.yml -f environment=dev

# Create a release
git tag -a v1.0.0 -m "Release v1.0.0"
git push origin v1.0.0
```

### Monitoring Workflows

```bash
# List recent runs
gh run list --limit 10

# Watch a specific run
gh run watch RUN_ID

# View logs
gh run view RUN_ID --log

# Download artifacts
gh run download RUN_ID
```

### Managing Secrets

```bash
# List secrets
gh secret list

# Set a secret
gh secret set SECRET_NAME --body "value"

# Delete a secret
gh secret delete SECRET_NAME
```

## Customization

### Adding New Workflows

1. Create new file in `.github/workflows/`
2. Define triggers and jobs
3. Add required secrets
4. Update documentation

### Modifying Existing Workflows

1. Edit workflow YAML file
2. Test in a feature branch
3. Review changes in PR
4. Merge to main

### Environment-Specific Configuration

Use environment-specific variables:

```yaml
env:
  BUCKET_NAME: ${{ secrets[format('BUCKET_NAME_{0}', inputs.environment)] }}
```

## Troubleshooting

### Common Issues

**Workflow fails with permission error:**
- Check IAM role permissions
- Verify GitHub secrets are set correctly
- Ensure AWS credentials haven't expired

**Terraform state locked:**
```bash
terraform force-unlock LOCK_ID
```

**Lambda package too large:**
- Use Lambda Layers for dependencies
- Exclude unnecessary files
- Upload to S3 for packages >50MB

**Glue job can't find module:**
- Verify python-libs.zip uploaded to S3
- Check --extra-py-files argument
- Ensure dependencies compatible with Glue Python version

### Debug Mode

Enable debug logging:

```bash
# In workflow file, add:
env:
  ACTIONS_STEP_DEBUG: true
  ACTIONS_RUNNER_DEBUG: true
```

## Best Practices

1. ✅ **Test locally before pushing**
2. ✅ **Keep secrets in Secrets Manager**
3. ✅ **Use feature branches and PRs**
4. ✅ **Review security scan results**
5. ✅ **Monitor deployment CloudWatch logs**
6. ✅ **Tag releases with semantic versioning**
7. ✅ **Document infrastructure changes**
8. ✅ **Maintain test coverage above 80%**

## Resources

- 📚 [Full CI/CD Documentation](../docs/CICD.md)
- 📖 [Quick Reference Guide](../docs/CICD-QUICK-REFERENCE.md)
- 🔧 [Setup Script](../scripts/setup-cicd.sh)
- 🐛 [Issue Tracker](https://github.com/YOUR_USERNAME/production-grade-data-pipeline-demo/issues)
- 💬 [Discussions](https://github.com/YOUR_USERNAME/production-grade-data-pipeline-demo/discussions)

## Contributing

When contributing to CI/CD:

1. Create feature branch
2. Make changes with tests
3. Update documentation
4. Submit PR with clear description
5. Ensure all checks pass
6. Request review from maintainers

## License

This CI/CD implementation is part of the Production-Grade Data Pipeline Demo project and follows the same license (MIT).

---

**Maintained by:** DevOps Team
**Last Updated:** 2026-01-09
**CI/CD Version:** 1.0.0
