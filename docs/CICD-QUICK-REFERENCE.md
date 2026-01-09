# CI/CD Quick Reference Guide

## Quick Start

### Run Workflows Manually

```bash
# CI Tests
gh workflow run ci.yml

# Security Scan
gh workflow run security.yml

# Deploy to Dev
gh workflow run terraform-deploy.yml -f environment=dev -f action=apply
gh workflow run deploy-lambda.yml -f environment=dev
gh workflow run deploy-glue.yml -f environment=dev
gh workflow run deploy-emr.yml -f environment=dev

# Deploy to Production
gh workflow run deploy-lambda.yml -f environment=prod -f function_name=api-ingestion
```

## Common Commands

### GitHub CLI

```bash
# Install GitHub CLI
brew install gh  # macOS
# or download from https://cli.github.com

# Authenticate
gh auth login

# List workflows
gh workflow list

# View workflow runs
gh run list --workflow=ci.yml --limit 10

# View specific run
gh run view RUN_ID

# Watch run in real-time
gh run watch RUN_ID

# Re-run failed jobs
gh run rerun RUN_ID --failed

# Download artifacts
gh run download RUN_ID
```

### AWS CLI Commands

```bash
# Lambda
aws lambda list-functions --query 'Functions[?contains(FunctionName, `data-pipeline`)].FunctionName'
aws lambda get-function --function-name FUNCTION_NAME
aws lambda invoke --function-name FUNCTION_NAME output.json

# Glue
aws glue list-jobs --query 'JobNames[?contains(@, `data-pipeline`)]'
aws glue get-job --job-name JOB_NAME
aws glue start-job-run --job-name JOB_NAME

# EMR
aws emr list-clusters --active
aws emr describe-cluster --cluster-id CLUSTER_ID

# S3
aws s3 ls s3://bucket-name/path/
aws s3 cp local-file s3://bucket-name/path/

# Secrets Manager
aws secretsmanager list-secrets
aws secretsmanager get-secret-value --secret-id SECRET_NAME
```

## Workflow Triggers

| Workflow | Auto Trigger | Manual Trigger | Scheduled |
|----------|-------------|----------------|-----------|
| CI | Push, PR | ✅ | ❌ |
| Security | Push, PR | ✅ | ✅ Weekly |
| Terraform | Push (terraform/**) | ✅ | ❌ |
| Lambda | Push (python/**) | ✅ | ❌ |
| Glue | Push (etl/glue_jobs/**) | ✅ | ❌ |
| EMR | Push (etl/emr_jobs/**) | ✅ | ❌ |
| SQL | Push (sql/**) | ✅ | ❌ |
| Release | Tag push (v*.*.*) | ✅ | ❌ |

## Environment Flow

```
┌─────────┐    auto     ┌──────────┐   approval   ┌────────────┐
│   Dev   │ ────────▶   │ Staging  │ ───────────▶ │ Production │
└─────────┘             └──────────┘              └────────────┘
```

- **Dev**: Automatic deployment on push to main
- **Staging**: Manual trigger + optional approval
- **Production**: Manual trigger + required approval

## Status Checks

### Required Checks for PR Merge

- ✅ Code Quality Checks
- ✅ Unit Tests
- ✅ Integration Tests
- ✅ SQL Validation
- ✅ Dependency Security Check

### Optional Checks

- ⚠️ Pylint
- ⚠️ MyPy Type Checking
- ⚠️ SQL Formatting

## Secrets Required

### Repository Secrets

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

### Add Secret

```bash
# Via GitHub CLI
gh secret set SECRET_NAME --body "SECRET_VALUE"

# Via GitHub UI
Settings → Secrets and variables → Actions → New repository secret
```

## Deployment Scenarios

### Scenario 1: Deploy New Lambda Function

```bash
# 1. Ensure tests pass
pytest tests/unit/ -v

# 2. Commit and push
git add .
git commit -m "feat: add new lambda function"
git push origin main

# 3. Monitor deployment
gh run watch

# 4. Verify in AWS
aws lambda get-function --function-name data-pipeline-FUNCTION-dev
```

### Scenario 2: Update Glue Job

```bash
# 1. Test locally with spark-submit
spark-submit etl/glue_jobs/your-job.py --dryrun

# 2. Push changes
git push origin main

# 3. Workflow auto-deploys to dev

# 4. For production
gh workflow run deploy-glue.yml -f environment=prod -f job_name=your-job
```

### Scenario 3: Infrastructure Change

```bash
# 1. Make Terraform changes
cd terraform
terraform fmt

# 2. Create PR
git checkout -b feature/new-infrastructure
git push origin feature/new-infrastructure
gh pr create

# 3. Review plan in PR comments

# 4. Merge PR (auto-deploys to dev)

# 5. Deploy to prod
gh workflow run terraform-deploy.yml -f environment=prod -f action=plan
# Review plan
gh workflow run terraform-deploy.yml -f environment=prod -f action=apply
```

### Scenario 4: Emergency Rollback

```bash
# Lambda - Revert to previous version
aws lambda update-alias \
  --function-name data-pipeline-FUNCTION-prod \
  --name live \
  --function-version PREVIOUS_VERSION

# Glue - Restore from backup
TIMESTAMP="20260109-120000"
aws s3 cp s3://glue-scripts-prod/backups/$TIMESTAMP/job.py \
  s3://glue-scripts-prod/scripts/job.py

# Terraform - Revert commit
git revert COMMIT_HASH
git push origin main
```

### Scenario 5: Create Release

```bash
# 1. Ensure main branch is stable
gh run list --branch=main --limit=1

# 2. Create and push tag
git tag -a v1.0.0 -m "Release v1.0.0: Initial production release"
git push origin v1.0.0

# 3. Monitor release workflow
gh run watch

# 4. Check GitHub releases
gh release view v1.0.0

# 5. Download artifacts
gh release download v1.0.0
```

## Debugging Workflows

### View Logs

```bash
# List recent runs
gh run list --limit 5

# View specific run
gh run view RUN_ID --log

# View logs for specific job
gh run view RUN_ID --job=JOB_ID --log

# Download all logs
gh run download RUN_ID
```

### Common Failures

#### Test Failures
```bash
# Run locally first
pytest tests/ -v --tb=short

# Check coverage
pytest tests/ --cov=python --cov-report=html
open htmlcov/index.html
```

#### Linting Failures
```bash
# Auto-fix with Black
black python/ etl/ tests/

# Check Flake8 issues
flake8 python/ etl/ tests/ --statistics

# Fix SQL issues
sqlfluff fix sql/ --dialect postgres
```

#### Deployment Failures
```bash
# Check AWS CloudWatch logs
aws logs tail /aws/lambda/FUNCTION_NAME --follow

# Check Glue job logs
aws logs tail /aws-glue/jobs/logs-v2 --follow

# Verify S3 uploads
aws s3 ls s3://BUCKET/path/ --recursive
```

## Performance Tips

### Speed Up Workflows

1. **Use caching**
   - pip dependencies cached automatically
   - Add custom caches for node_modules, etc.

2. **Run jobs in parallel**
   - Independent jobs run concurrently
   - Use matrix strategy for multiple environments

3. **Skip unnecessary jobs**
   - Use path filters to trigger only relevant workflows
   - Skip CI on documentation changes

### Reduce Costs

1. **Use self-hosted runners** for frequent builds
2. **Optimize artifact retention** (default: 30 days)
3. **Cancel redundant runs** when force-pushing
4. **Use GitHub Actions cache** effectively

## Monitoring

### Status Badges

Add to README.md:

```markdown
![CI](https://github.com/username/repo/workflows/CI/badge.svg)
![Security](https://github.com/username/repo/workflows/Security/badge.svg)
![Deploy](https://github.com/username/repo/workflows/Deploy/badge.svg)
```

### Notifications

```bash
# GitHub CLI watch
gh run watch RUN_ID

# Email notifications
# Settings → Notifications → Actions

# Slack integration
# Install GitHub app in Slack workspace
```

## Troubleshooting Checklist

- [ ] All required secrets configured?
- [ ] AWS credentials valid and not expired?
- [ ] IAM permissions sufficient?
- [ ] S3 buckets exist and accessible?
- [ ] Terraform state not locked?
- [ ] GitHub Actions minutes not exhausted?
- [ ] No conflicting workflow runs?
- [ ] Branch protection rules satisfied?
- [ ] All PR checks passing?

## Support

- 📚 Full Documentation: [docs/CICD.md](./CICD.md)
- 🐛 Issues: [GitHub Issues](https://github.com/username/repo/issues)
- 💬 Discussions: [GitHub Discussions](https://github.com/username/repo/discussions)

## Useful Links

- [GitHub Actions Docs](https://docs.github.com/en/actions)
- [AWS CLI Reference](https://awscli.amazonaws.com/v2/documentation/api/latest/index.html)
- [Terraform CLI](https://www.terraform.io/cli)
- [Project Wiki](https://github.com/username/repo/wiki)

---

**Quick Access Commands:**

```bash
# Save these aliases in ~/.bashrc or ~/.zshrc
alias gh-ci='gh workflow run ci.yml'
alias gh-deploy-dev='gh workflow run deploy-lambda.yml -f environment=dev'
alias gh-deploy-prod='gh workflow run deploy-lambda.yml -f environment=prod'
alias gh-logs='gh run list --limit 5'
alias gh-watch='gh run watch'
```
