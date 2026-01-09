# Architecture Documentation

Copyright 2024 Omar Miranda
Licensed under the Apache License, Version 2.0

## Table of Contents

1. [Overview](#overview)
2. [High-Level Architecture](#high-level-architecture)
3. [Data Flow](#data-flow)
4. [Components](#components)
5. [Design Decisions](#design-decisions)
6. [Security Architecture](#security-architecture)
7. [Scalability Considerations](#scalability-considerations)

## Overview

This document describes the architecture of the Data Engineering Portfolio Project, a production-grade data platform demonstrating end-to-end ETL/ELT capabilities on AWS.

### Architecture Pattern

The system follows a **Lambda Architecture** pattern with three distinct layers:

```
┌─────────────────────────────────────────────────────────┐
│                    PRESENTATION LAYER                    │
│              (Power BI / Analytics Tools)                │
└───────────────────────┬─────────────────────────────────┘
                        │
┌───────────────────────┴─────────────────────────────────┐
│                     SERVING LAYER                        │
│             (Amazon Redshift - Star Schema)              │
└───────────────────────┬─────────────────────────────────┘
                        │
┌───────────────────────┴─────────────────────────────────┐
│                   PROCESSING LAYER                       │
│         (AWS Glue + EMR - PySpark Transformations)       │
└───────────────────────┬─────────────────────────────────┘
                        │
┌───────────────────────┴─────────────────────────────────┐
│                     STORAGE LAYER                        │
│              (Amazon S3 - Data Lake Zones)               │
│           Raw → Stage → Curated (Medallion)              │
└───────────────────────┬─────────────────────────────────┘
                        │
┌───────────────────────┴─────────────────────────────────┐
│                    INGESTION LAYER                       │
│         (Lambda Functions + Data Generators)             │
└─────────────────────────────────────────────────────────┘
```

## High-Level Architecture

### System Components Diagram

```
┌──────────────────────────────────────────────────────────────┐
│                        DATA SOURCES                          │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐   │
│  │ Synthetic│  │   APIs   │  │   CSV    │  │  Stream  │   │
│  │   Data   │  │   REST   │  │  Files   │  │   IoT    │   │
│  └─────┬────┘  └─────┬────┘  └─────┬────┘  └─────┬────┘   │
└────────┼─────────────┼─────────────┼─────────────┼─────────┘
         │             │             │             │
         └─────────────┴──────┬──────┴─────────────┘
                              │
         ┌────────────────────▼─────────────────────┐
         │      INGESTION LAYER (AWS Lambda)        │
         │  • Python Data Generators                │
         │  • API Polling Functions                 │
         │  • Event-Driven Processors               │
         └────────────────────┬─────────────────────┘
                              │
         ┌────────────────────▼─────────────────────┐
         │   STORAGE LAYER (Amazon S3 Data Lake)    │
         │  ┌──────────────────────────────────┐    │
         │  │ RAW ZONE (7-day retention)       │    │
         │  │ • Landing zone for raw data      │    │
         │  │ • CSV/JSON/Parquet formats       │    │
         │  │ • Date partitioned               │    │
         │  └──────────────┬───────────────────┘    │
         │  ┌──────────────▼───────────────────┐    │
         │  │ STAGE ZONE (30-day retention)    │    │
         │  │ • Cleansed & validated           │    │
         │  │ • Parquet format                 │    │
         │  │ • Schema enforced                │    │
         │  └──────────────┬───────────────────┘    │
         │  ┌──────────────▼───────────────────┐    │
         │  │ CURATED ZONE (permanent)         │    │
         │  │ • Star schema structure          │    │
         │  │ • Analytics-ready datasets       │    │
         │  │ • Optimized Parquet              │    │
         │  └──────────────────────────────────┘    │
         └────────────────────┬─────────────────────┘
                              │
         ┌────────────────────▼─────────────────────┐
         │   PROCESSING LAYER (AWS Glue + EMR)      │
         │  • PySpark ETL Jobs                      │
         │  • Data Quality Checks                   │
         │  • Business Logic Transformations        │
         │  • Incremental Processing                │
         └────────────────────┬─────────────────────┘
                              │
         ┌────────────────────▼─────────────────────┐
         │  SERVING LAYER (Amazon Redshift)         │
         │  ┌──────────────────────────────────┐    │
         │  │ STAR SCHEMA                      │    │
         │  │ • Dimension Tables (SCD Type 2)  │    │
         │  │ • Fact Tables                    │    │
         │  │ • Aggregate Tables               │    │
         │  │ • Analytical Views               │    │
         │  └──────────────────────────────────┘    │
         └────────────────────┬─────────────────────┘
                              │
         ┌────────────────────▼─────────────────────┐
         │   PRESENTATION LAYER (Power BI)          │
         │  • Executive Dashboards                  │
         │  • Operational Reports                   │
         │  • Ad-hoc Analysis                       │
         └──────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────────┐
│              CROSS-CUTTING CONCERNS                          │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐   │
│  │   IAM    │  │CloudWatch│  │   SNS    │  │ Terraform│   │
│  │ Security │  │Monitoring│  │ Alerts   │  │   IaC    │   │
│  └──────────┘  └──────────┘  └──────────┘  └──────────┘   │
└──────────────────────────────────────────────────────────────┘
```

## Data Flow

### End-to-End Pipeline Flow

1. **Data Generation/Ingestion**
   - Python generators create synthetic data
   - Data written to S3 raw zone with date partitioning
   - S3 events trigger downstream processing

2. **Raw → Stage Transformation**
   - AWS Glue crawler catalogs raw data
   - Glue job reads raw CSV/JSON files
   - Cleansing operations:
     - Remove duplicates
     - Validate data types
     - Filter invalid records
     - Add processing metadata
   - Output: Parquet files in stage zone

3. **Stage → Curated Transformation**
   - Glue job reads stage Parquet files
   - Business transformations:
     - Create dimension tables with surrogate keys
     - Implement SCD Type 2 for historical tracking
     - Build fact tables with foreign key relationships
     - Generate aggregate tables
   - Output: Star schema structure in curated zone

4. **Data Warehouse Loading**
   - Redshift COPY commands load from curated zone
   - Tables maintain star schema structure
   - Views provide simplified access patterns

5. **Analytics & Reporting**
   - Power BI connects via DirectQuery
   - Complex SQL analytics queries
   - Real-time dashboards

### Data Lineage

```
customers.csv ──► raw/customers/ ──► stage/customers/ ──► curated/dimensions/dim_customers/ ──► Redshift.dim_customers
products.csv  ──► raw/products/  ──► stage/products/  ──► curated/dimensions/dim_products/  ──► Redshift.dim_products
transactions.csv ► raw/transactions/ ► stage/transactions/ ► curated/facts/fact_transactions/ ► Redshift.fact_transactions
```

## Components

### 1. Ingestion Layer

**Technologies**: Python, AWS Lambda

**Components**:
- [`python/data_generators/`](../python/data_generators/) - Synthetic data generation
  - `customers.py` - Customer dimension data
  - `products.py` - Product catalog data
  - `transactions.py` - Transaction fact data

**Key Features**:
- Configurable record volumes
- Realistic data distributions
- Time-series patterns
- Multiple output formats (CSV/JSON/Parquet)

### 2. Storage Layer (Data Lake)

**Technology**: Amazon S3

**Structure**: Three-zone medallion architecture

#### Raw Zone (`s3://bucket/raw/`)
- **Purpose**: Landing zone for ingested data
- **Retention**: 7 days (lifecycle policy to Glacier)
- **Format**: Source formats (CSV, JSON)
- **Partitioning**: `date=YYYY-MM-DD/`
- **Key Features**:
  - Minimal transformation
  - Preserves original data
  - Audit trail

#### Stage Zone (`s3://bucket/stage/`)
- **Purpose**: Cleansed and validated data
- **Retention**: 30 days (lifecycle policy to Glacier)
- **Format**: Parquet with Snappy compression
- **Partitioning**: By entity and date
- **Key Features**:
  - Schema enforcement
  - Data type casting
  - Deduplication
  - Quality scores

#### Curated Zone (`s3://bucket/curated/`)
- **Purpose**: Analytics-ready datasets
- **Retention**: Permanent (with versioning)
- **Format**: Optimized Parquet
- **Structure**: Star schema (dimensions/facts/aggregates)
- **Key Features**:
  - Business logic applied
  - Surrogate keys assigned
  - Optimized for queries
  - SCD Type 2 history

**See**: [Terraform S3 Module](../terraform/modules/s3/)

### 3. Processing Layer

**Technologies**: AWS Glue (PySpark), Amazon EMR

**Components**:

#### Glue Jobs
- [`etl/glue_jobs/raw_to_stage.py`](../etl/glue_jobs/raw_to_stage.py)
  - Data cleansing and validation
  - Schema enforcement
  - Quality checks

- [`etl/glue_jobs/stage_to_curated.py`](../etl/glue_jobs/stage_to_curated.py)
  - Star schema modeling
  - SCD Type 2 implementation
  - Business logic transformations

#### ETL Framework
- [`python/etl_framework/`](../python/etl_framework/)
  - Reusable base classes
  - Configuration management
  - Logging infrastructure

**See**: [Pipeline Flow Documentation](pipeline_flow.md)

### 4. Serving Layer (Data Warehouse)

**Technology**: Amazon Redshift

**Schema Design**: Star Schema

#### Tables
- **Dimensions**: [`sql/ddl/02_dimensions.sql`](../sql/ddl/02_dimensions.sql)
  - `dim_customers` - Customer dimension (SCD Type 2)
  - `dim_products` - Product dimension (SCD Type 2)
  - `dim_time` - Date/time dimension
  - `dim_location` - Geographic dimension

- **Facts**: [`sql/ddl/03_facts.sql`](../sql/ddl/03_facts.sql)
  - `fact_transactions` - Order transactions
  - `fact_daily_sales` - Daily aggregates

- **Views**: [`sql/ddl/04_views.sql`](../sql/ddl/04_views.sql)
  - `vw_transaction_details` - Denormalized transactions
  - `vw_customer_summary` - Customer metrics
  - `vw_product_performance` - Product analytics

**Optimization**:
- Distribution keys: Co-locate joins
- Sort keys: Optimize filtering
- Compression: Automatic encoding
- Materialized views: Pre-compute aggregations

### 5. Orchestration & Monitoring

**Technologies**: AWS Step Functions, CloudWatch, SNS

**Components**:
- Step Functions workflows for DAG orchestration
- CloudWatch dashboards for metrics visualization
- CloudWatch alarms for failure detection
- SNS topics for alert notifications

**See**: [Terraform Monitoring Module](../terraform/modules/monitoring/)

## Design Decisions

### 1. Why Medallion Architecture (Raw/Stage/Curated)?

**Decision**: Implement three-zone data lake

**Rationale**:
- **Separation of concerns**: Each zone has distinct purpose
- **Data lineage**: Clear audit trail from source to analytics
- **Reprocessing**: Can replay transformations from raw data
- **Cost optimization**: Apply lifecycle policies per zone
- **Compliance**: Retain raw data for regulatory requirements

**Trade-offs**:
- Increased storage costs (mitigated by lifecycle policies)
- More complex pipeline (offset by clear boundaries)

### 2. Why Star Schema vs. Data Vault?

**Decision**: Star schema for data warehouse

**Rationale**:
- **Query performance**: Fewer joins for analytics queries
- **BI tool compatibility**: Power BI optimized for star schemas
- **Simplicity**: Easier for analysts to understand
- **Proven pattern**: Well-documented best practices

**When to use Data Vault**:
- Highly volatile source systems
- Frequent schema changes
- Multiple source systems for same entity
- Audit requirements for every change

### 3. Why AWS Glue vs. Airflow?

**Decision**: AWS Glue for ETL orchestration

**Rationale**:
- **Serverless**: No infrastructure to manage
- **Auto-scaling**: Handles variable workloads
- **Cost-effective**: Pay only for job execution time
- **Integrated**: Native AWS service integration
- **Catalog**: Built-in metadata management

**When to use Airflow**:
- Complex dependencies between tasks
- Need for custom operators
- On-premises or multi-cloud requirements
- More granular control over execution

### 4. Why Parquet vs. ORC?

**Decision**: Parquet for data lake storage

**Rationale**:
- **Columnar format**: Efficient for analytical queries
- **Compression**: Snappy compression reduces storage
- **Schema evolution**: Supports adding columns
- **Ecosystem support**: Wide tool compatibility
- **Splittable**: Enables parallel processing

**Performance**:
- 10-100x smaller than CSV
- 10-100x faster queries vs. JSON

### 5. Why SCD Type 2 vs. Type 1?

**Decision**: SCD Type 2 for key dimensions

**Rationale**:
- **Historical accuracy**: Preserve attribute changes over time
- **Point-in-time analysis**: Query as-of any date
- **Compliance**: Audit trail requirements
- **Trend analysis**: Track how attributes evolve

**Implementation**: See [`sql/ddl/02_dimensions.sql`](../sql/ddl/02_dimensions.sql)

## Security Architecture

### 1. Network Security

```
┌─────────────────────────────────────────┐
│            Internet                     │
└───────────────┬─────────────────────────┘
                │ (HTTPS only)
┌───────────────▼─────────────────────────┐
│      AWS CloudFront (optional)          │
└───────────────┬─────────────────────────┘
                │
┌───────────────▼─────────────────────────┐
│         Public Subnet                   │
│  • NAT Gateway                          │
│  • Bastion Host (optional)              │
└───────────────┬─────────────────────────┘
                │
┌───────────────▼─────────────────────────┐
│        Private Subnet                   │
│  • Redshift Cluster                     │
│  • Glue Jobs (VPC mode)                 │
│  • Lambda Functions (VPC mode)          │
└─────────────────────────────────────────┘
```

### 2. IAM Security

**Principle of Least Privilege**:
- Separate roles for each service
- Resource-specific policies
- No wildcards in production

**Role Structure**:
```
glue-service-role
  ├── S3 Read/Write (specific buckets)
  ├── Glue Catalog access
  └── CloudWatch Logs write

redshift-service-role
  ├── S3 Read (curated bucket only)
  └── CloudWatch Logs write

lambda-execution-role
  ├── S3 Read (raw bucket)
  ├── Glue StartJobRun
  └── CloudWatch Logs write
```

**See**: [Terraform IAM Module](../terraform/modules/iam/)

### 3. Data Security

**Encryption**:
- **At rest**: S3 SSE-S3, Redshift encryption
- **In transit**: TLS 1.2+ for all communications

**Access Control**:
- S3 bucket policies (no public access)
- Redshift security groups (restricted IPs)
- IAM authentication for Redshift

**Secrets Management**:
- AWS Secrets Manager for database credentials
- No hardcoded passwords
- Rotation policies enabled

### 4. Compliance

**Data Residency**: All data in single AWS region

**Audit Logging**:
- CloudTrail for AWS API calls
- S3 access logs
- Redshift audit logs

**Data Retention**:
- Raw: 7 days
- Stage: 30 days
- Curated: Permanent with versioning

## Scalability Considerations

### 1. Horizontal Scalability

**S3**:
- Unlimited storage capacity
- Automatic scaling
- Partitioning enables parallel processing

**Glue**:
- DPU scaling (2-100 workers)
- Auto-scaling based on data volume
- Job bookmarks for incremental processing

**Redshift**:
- Add nodes for compute scaling
- Elastic resize for quick scaling
- Concurrency scaling for query bursts

### 2. Performance Optimization

**Data Lake**:
- Partition pruning (date-based)
- Columnar format (Parquet)
- Compression (Snappy)
- File size optimization (128-512 MB)

**Redshift**:
- Distribution keys (co-locate joins)
- Sort keys (optimize filters)
- Materialized views (pre-compute)
- Result caching

**Glue Jobs**:
- Job bookmarks (incremental)
- Pushdown predicates
- Broadcast joins for small dimensions
- Repartitioning for skewed data

### 3. Cost Optimization

**Automated Cost Controls**:
- Redshift pause/resume via [`scripts/stop.sh`](../scripts/stop.sh)
- S3 lifecycle policies (Glacier transition)
- Spot instances for EMR
- Auto-terminating EMR clusters

**Monitoring**:
- CloudWatch cost metrics
- Budget alerts
- Resource tagging for cost allocation

**See**: [`scripts/status.sh`](../scripts/status.sh) for cost estimates

## Related Documentation

- [Setup Guide](setup_guide.md) - Step-by-step deployment
- [Pipeline Flow](pipeline_flow.md) - Detailed pipeline execution
- [API Documentation](api/) - Python module reference
- [README](../README.md) - Project overview

## References

- [AWS Well-Architected Framework](https://aws.amazon.com/architecture/well-architected/)
- [Kimball Dimensional Modeling](https://www.kimballgroup.com/data-warehouse-business-intelligence-resources/)
- [Medallion Architecture](https://www.databricks.com/glossary/medallion-architecture)
