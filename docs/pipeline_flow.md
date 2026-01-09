# Pipeline Flow Documentation

Copyright 2024 Omar Miranda
Licensed under the Apache License, Version 2.0

## Table of Contents

1. [Overview](#overview)
2. [Pipeline Architecture](#pipeline-architecture)
3. [Stage 1: Data Generation](#stage-1-data-generation)
4. [Stage 2: Raw to Stage Transformation](#stage-2-raw-to-stage-transformation)
5. [Stage 3: Stage to Curated Transformation](#stage-3-stage-to-curated-transformation)
6. [Stage 4: Data Warehouse Loading](#stage-4-data-warehouse-loading)
7. [Stage 5: Analytics Queries](#stage-5-analytics-queries)
8. [Error Handling](#error-handling)
9. [Performance Optimization](#performance-optimization)
10. [Monitoring & Observability](#monitoring--observability)

## Overview

This document provides detailed information about the data pipeline execution flow, from data generation through to analytics query execution.

### Pipeline Stages

```
┌─────────────────────────────────────────────────────────────────┐
│ STAGE 1: Data Generation                                        │
│ Python generators → CSV files → S3 Raw Zone                     │
└────────────────────────┬────────────────────────────────────────┘
                         │
┌────────────────────────▼────────────────────────────────────────┐
│ STAGE 2: Raw → Stage Transformation (Glue Job)                  │
│ CSV → Cleansing → Validation → Parquet (S3 Stage Zone)          │
└────────────────────────┬────────────────────────────────────────┘
                         │
┌────────────────────────▼────────────────────────────────────────┐
│ STAGE 3: Stage → Curated Transformation (Glue Job)              │
│ Parquet → Business Logic → Star Schema → S3 Curated Zone        │
└────────────────────────┬────────────────────────────────────────┘
                         │
┌────────────────────────▼────────────────────────────────────────┐
│ STAGE 4: Data Warehouse Loading                                 │
│ S3 Curated → Redshift COPY → Star Schema Tables                 │
└────────────────────────┬────────────────────────────────────────┘
                         │
┌────────────────────────▼────────────────────────────────────────┐
│ STAGE 5: Analytics Queries                                      │
│ SQL Analytics → Insights → Dashboards                           │
└─────────────────────────────────────────────────────────────────┘
```

**Total Execution Time**: ~10-12 minutes for 50K transactions

**Trigger**: Manual via [`scripts/run_pipeline.sh`](../scripts/run_pipeline.sh) or scheduled via AWS EventBridge

## Pipeline Architecture

### Execution Orchestration

```
run_pipeline.sh
    │
    ├─► Generate Data (Python)
    │   └─► Upload to S3 (boto3)
    │       └─► S3 Event
    │           └─► Lambda Trigger (optional)
    │
    ├─► Start Glue Job: raw-to-stage
    │   ├─► Read CSV from S3 Raw
    │   ├─► PySpark Transformations
    │   └─► Write Parquet to S3 Stage
    │
    ├─► Start Glue Job: stage-to-curated
    │   ├─► Read Parquet from S3 Stage
    │   ├─► PySpark Business Logic
    │   └─► Write Parquet to S3 Curated
    │
    ├─► Load to Redshift (psql)
    │   ├─► COPY from S3 Curated
    │   └─► Update Statistics
    │
    └─► Run Analytics Queries (psql)
        └─► Display Results
```

## Stage 1: Data Generation

**Script**: [`scripts/load_sample_data.sh`](../scripts/load_sample_data.sh)

### Process Flow

```bash
#!/bin/bash

# 1. Activate Python environment
source venv/bin/activate

# 2. Generate customer data
python python/data_generators/customers.py \
    --count 10000 \
    --output /tmp/sample_data/customers.csv

# 3. Generate product data
python python/data_generators/products.py \
    --count 1000 \
    --output /tmp/sample_data/products.csv

# 4. Generate transaction data
python python/data_generators/transactions.py \
    --count 50000 \
    --customers 10000 \
    --products 1000 \
    --output /tmp/sample_data/transactions.csv

# 5. Upload to S3 with partitioning
aws s3 cp /tmp/sample_data/customers.csv \
    s3://bucket/raw/customers/date=2024-01-15/customers.csv

aws s3 cp /tmp/sample_data/products.csv \
    s3://bucket/raw/products/date=2024-01-15/products.csv

aws s3 cp /tmp/sample_data/transactions.csv \
    s3://bucket/raw/transactions/date=2024-01-15/transactions.csv
```

### Data Generation Details

#### Customer Data Generator

**File**: [`python/data_generators/customers.py`](../python/data_generators/customers.py)

**Output Schema**:
```python
{
    "customer_id": str,        # CUST00000001
    "customer_name": str,      # Faker generated name
    "email": str,              # Faker generated email
    "phone": str,              # Faker phone number
    "address": str,            # Faker address
    "city": str,               # Faker city
    "state": str,              # Faker state
    "zip_code": str,           # Faker zip code
    "country": str,            # USA
    "customer_segment": str,   # Premium/Standard/Basic
    "signup_date": date,       # Random date in past year
}
```

**Distribution**:
- Premium: 20%
- Standard: 50%
- Basic: 30%

**Example Output**:
```csv
customer_id,customer_name,email,city,state,customer_segment,signup_date
CUST00000001,John Smith,john.smith@example.com,New York,NY,Premium,2023-03-15
CUST00000002,Jane Doe,jane.doe@example.com,Los Angeles,CA,Standard,2023-06-22
```

#### Product Data Generator

**File**: [`python/data_generators/products.py`](../python/data_generators/products.py)

**Output Schema**:
```python
{
    "product_id": str,         # PROD00000001
    "product_name": str,       # Generated product name
    "category": str,           # Electronics/Clothing/Home/Books/Sports
    "brand": str,              # Category-specific brand
    "price": decimal,          # Category-specific price range
    "cost": decimal,           # 60% of price
    "supplier": str,           # Generated supplier name
    "stock_quantity": int,     # Random 0-1000
}
```

**Category Distribution**:
- Electronics: 25% (price: $50-$2000)
- Clothing: 30% (price: $20-$300)
- Home: 20% (price: $30-$800)
- Books: 15% (price: $10-$50)
- Sports: 10% (price: $25-$500)

#### Transaction Data Generator

**File**: [`python/data_generators/transactions.py`](../python/data_generators/transactions.py)

**Output Schema**:
```python
{
    "order_id": str,           # ORD00000001
    "customer_id": str,        # Foreign key to customers
    "product_id": str,         # Foreign key to products
    "order_timestamp": datetime,
    "quantity": int,           # 1-10
    "unit_price": decimal,     # From products
    "order_amount": decimal,   # quantity * unit_price
    "discount_amount": decimal,# 0-20% based on segment
    "tax_amount": decimal,     # 8.5% of (order_amount - discount)
    "net_amount": decimal,     # order_amount - discount + tax
    "payment_method": str,     # Credit Card/Debit Card/PayPal/Cash
    "status": str,             # Completed/Pending/Cancelled
}
```

**Temporal Patterns**:
- Business hours (9 AM - 6 PM): 70% of transactions
- Evening (6 PM - 10 PM): 20% of transactions
- Night/Early morning: 10% of transactions
- Weekend boost: 30% more transactions on Sat/Sun

**Business Rules**:
- Premium customers: 10-20% discount
- Standard customers: 5-10% discount
- Basic customers: 0-5% discount
- 5% of orders are Cancelled
- 3% of orders are Pending

### Data Volume and Timing

| Dataset | Records | Size (CSV) | Generation Time |
|---------|---------|------------|-----------------|
| Customers | 10,000 | ~2 MB | 5 seconds |
| Products | 1,000 | ~200 KB | 1 second |
| Transactions | 50,000 | ~8 MB | 10 seconds |

**Total**: ~10 MB, ~16 seconds to generate

## Stage 2: Raw to Stage Transformation

**Glue Job**: [`etl/glue_jobs/raw_to_stage.py`](../etl/glue_jobs/raw_to_stage.py)

### Job Configuration

```python
job_params = {
    "job-name": "raw-to-stage-job",
    "worker-type": "G.1X",
    "number-of-workers": 2,
    "glue-version": "4.0",
    "max-retries": 1,
    "timeout": 10,  # minutes
}
```

### Transformation Steps

#### 2.1 Read Raw Data

```python
# Read customers from S3 raw zone
customers_df = spark.read \
    .format("csv") \
    .option("header", "true") \
    .option("inferSchema", "true") \
    .load("s3://bucket/raw/customers/")

# Read products
products_df = spark.read \
    .format("csv") \
    .option("header", "true") \
    .option("inferSchema", "true") \
    .load("s3://bucket/raw/products/")

# Read transactions
transactions_df = spark.read \
    .format("csv") \
    .option("header", "true") \
    .option("inferSchema", "true") \
    .load("s3://bucket/raw/transactions/")
```

#### 2.2 Data Cleansing

```python
from pyspark.sql import functions as F

# Customers cleansing
customers_clean = customers_df \
    .dropDuplicates(['customer_id']) \
    .filter(F.col('customer_id').isNotNull()) \
    .filter(F.col('email').isNotNull()) \
    .filter(F.col('email').rlike(r'^[\w\.-]+@[\w\.-]+\.\w+$')) \
    .withColumn('customer_name', F.trim(F.col('customer_name'))) \
    .withColumn('email', F.lower(F.col('email'))) \
    .withColumn('processed_at', F.current_timestamp())

# Products cleansing
products_clean = products_df \
    .dropDuplicates(['product_id']) \
    .filter(F.col('product_id').isNotNull()) \
    .filter(F.col('price') > 0) \
    .withColumn('product_name', F.trim(F.col('product_name'))) \
    .withColumn('category', F.upper(F.col('category'))) \
    .withColumn('processed_at', F.current_timestamp())

# Transactions cleansing
transactions_clean = transactions_df \
    .dropDuplicates(['order_id']) \
    .filter(F.col('order_id').isNotNull()) \
    .filter(F.col('customer_id').isNotNull()) \
    .filter(F.col('product_id').isNotNull()) \
    .filter(F.col('net_amount') > 0) \
    .filter(F.col('quantity') > 0) \
    .withColumn('processed_at', F.current_timestamp())
```

#### 2.3 Data Type Casting

```python
# Ensure correct data types
customers_typed = customers_clean \
    .withColumn('signup_date', F.to_date('signup_date'))

products_typed = products_clean \
    .withColumn('price', F.col('price').cast('decimal(10,2)')) \
    .withColumn('cost', F.col('cost').cast('decimal(10,2)')) \
    .withColumn('stock_quantity', F.col('stock_quantity').cast('int'))

transactions_typed = transactions_clean \
    .withColumn('order_timestamp', F.to_timestamp('order_timestamp')) \
    .withColumn('quantity', F.col('quantity').cast('int')) \
    .withColumn('unit_price', F.col('unit_price').cast('decimal(10,2)')) \
    .withColumn('order_amount', F.col('order_amount').cast('decimal(10,2)')) \
    .withColumn('discount_amount', F.col('discount_amount').cast('decimal(10,2)')) \
    .withColumn('tax_amount', F.col('tax_amount').cast('decimal(10,2)')) \
    .withColumn('net_amount', F.col('net_amount').cast('decimal(10,2)'))
```

#### 2.4 Data Quality Checks

```python
# Calculate quality metrics
customers_quality = customers_typed.count()
customers_invalid = customers_df.count() - customers_quality

products_quality = products_typed.count()
products_invalid = products_df.count() - products_quality

transactions_quality = transactions_typed.count()
transactions_invalid = transactions_df.count() - transactions_quality

# Log quality metrics
print(f"Customers: {customers_quality} valid, {customers_invalid} invalid")
print(f"Products: {products_quality} valid, {products_invalid} invalid")
print(f"Transactions: {transactions_quality} valid, {transactions_invalid} invalid")
```

#### 2.5 Write to Stage Zone

```python
# Write customers to stage zone (Parquet)
customers_typed.write \
    .mode('overwrite') \
    .format('parquet') \
    .option('compression', 'snappy') \
    .save('s3://bucket/stage/customers/')

# Write products
products_typed.write \
    .mode('overwrite') \
    .format('parquet') \
    .option('compression', 'snappy') \
    .save('s3://bucket/stage/products/')

# Write transactions with date partitioning
transactions_typed.write \
    .mode('overwrite') \
    .format('parquet') \
    .option('compression', 'snappy') \
    .partitionBy('order_date') \
    .save('s3://bucket/stage/transactions/')
```

### Performance Metrics

| Dataset | Input Size | Output Size | Processing Time | Data Reduction |
|---------|------------|-------------|-----------------|----------------|
| Customers | 2 MB CSV | 600 KB Parquet | 20s | 70% |
| Products | 200 KB CSV | 80 KB Parquet | 10s | 60% |
| Transactions | 8 MB CSV | 2.5 MB Parquet | 45s | 69% |

**Total Stage Time**: ~2-3 minutes (including Glue startup overhead)

## Stage 3: Stage to Curated Transformation

**Glue Job**: [`etl/glue_jobs/stage_to_curated.py`](../etl/glue_jobs/stage_to_curated.py)

### Job Configuration

```python
job_params = {
    "job-name": "stage-to-curated-job",
    "worker-type": "G.1X",
    "number-of-workers": 3,  # More workers for joins
    "glue-version": "4.0",
    "max-retries": 1,
    "timeout": 15,  # minutes
}
```

### Transformation Steps

#### 3.1 Read Stage Data

```python
# Read from stage zone
customers_df = spark.read.parquet('s3://bucket/stage/customers/')
products_df = spark.read.parquet('s3://bucket/stage/products/')
transactions_df = spark.read.parquet('s3://bucket/stage/transactions/')
```

#### 3.2 Create Dimension Tables

**Customer Dimension (SCD Type 2)**:

```python
from pyspark.sql.window import Window

# Create customer dimension with SCD Type 2
dim_customers = customers_df \
    .withColumn('customer_sk', F.monotonically_increasing_id()) \
    .withColumn('effective_start_date', F.col('signup_date')) \
    .withColumn('effective_end_date', F.lit('9999-12-31').cast('date')) \
    .withColumn('is_current', F.lit(True)) \
    .select(
        'customer_sk',
        'customer_id',
        'customer_name',
        'email',
        'phone',
        'address',
        'city',
        'state',
        'zip_code',
        'country',
        'customer_segment',
        'effective_start_date',
        'effective_end_date',
        'is_current'
    )
```

**Product Dimension (SCD Type 2)**:

```python
dim_products = products_df \
    .withColumn('product_sk', F.monotonically_increasing_id()) \
    .withColumn('effective_start_date', F.current_date()) \
    .withColumn('effective_end_date', F.lit('9999-12-31').cast('date')) \
    .withColumn('is_current', F.lit(True)) \
    .select(
        'product_sk',
        'product_id',
        'product_name',
        'category',
        'brand',
        'price',
        'cost',
        'supplier',
        'effective_start_date',
        'effective_end_date',
        'is_current'
    )
```

**Time Dimension**:

```python
# Generate time dimension from transactions
dim_time = transactions_df \
    .select(F.to_date('order_timestamp').alias('date')) \
    .distinct() \
    .withColumn('time_sk', F.date_format('date', 'yyyyMMdd').cast('bigint')) \
    .withColumn('year', F.year('date')) \
    .withColumn('quarter', F.quarter('date')) \
    .withColumn('month', F.month('date')) \
    .withColumn('month_name', F.date_format('date', 'MMMM')) \
    .withColumn('day', F.dayofmonth('date')) \
    .withColumn('day_of_week', F.dayofweek('date')) \
    .withColumn('day_name', F.date_format('date', 'EEEE')) \
    .withColumn('is_weekend',
        F.when(F.dayofweek('date').isin([1, 7]), True).otherwise(False)
    ) \
    .withColumn('week_of_year', F.weekofyear('date'))
```

**Location Dimension**:

```python
# Extract unique locations from customers
dim_location = customers_df \
    .select('city', 'state', 'zip_code', 'country') \
    .distinct() \
    .withColumn('location_sk', F.monotonically_increasing_id())
```

#### 3.3 Create Fact Tables

**Transaction Fact Table**:

```python
# Join transactions with dimensions to get surrogate keys
fact_transactions = transactions_df \
    .join(
        dim_customers.select('customer_sk', 'customer_id'),
        'customer_id',
        'left'
    ) \
    .join(
        dim_products.select('product_sk', 'product_id'),
        'product_id',
        'left'
    ) \
    .join(
        dim_time.select('time_sk', 'date'),
        F.to_date(transactions_df.order_timestamp) == dim_time.date,
        'left'
    ) \
    .withColumn('transaction_sk', F.monotonically_increasing_id()) \
    .select(
        'transaction_sk',
        'order_id',
        'customer_sk',
        'product_sk',
        'time_sk',
        'order_timestamp',
        'quantity',
        'unit_price',
        'order_amount',
        'discount_amount',
        'tax_amount',
        'net_amount',
        'payment_method',
        'status'
    )
```

**Daily Sales Aggregate**:

```python
fact_daily_sales = fact_transactions \
    .join(dim_products.select('product_sk', 'category'), 'product_sk') \
    .join(dim_time.select('time_sk', 'date'), 'time_sk') \
    .groupBy('date', 'category') \
    .agg(
        F.count('order_id').alias('order_count'),
        F.sum('net_amount').alias('total_revenue'),
        F.avg('net_amount').alias('avg_order_value'),
        F.sum('quantity').alias('total_quantity'),
        F.countDistinct('customer_sk').alias('unique_customers')
    ) \
    .withColumn('daily_sales_sk', F.monotonically_increasing_id())
```

#### 3.4 Write to Curated Zone

```python
# Write dimensions
dim_customers.write \
    .mode('overwrite') \
    .format('parquet') \
    .option('compression', 'snappy') \
    .save('s3://bucket/curated/dimensions/dim_customers/')

dim_products.write \
    .mode('overwrite') \
    .format('parquet') \
    .option('compression', 'snappy') \
    .save('s3://bucket/curated/dimensions/dim_products/')

dim_time.write \
    .mode('overwrite') \
    .format('parquet') \
    .option('compression', 'snappy') \
    .save('s3://bucket/curated/dimensions/dim_time/')

dim_location.write \
    .mode('overwrite') \
    .format('parquet') \
    .option('compression', 'snappy') \
    .save('s3://bucket/curated/dimensions/dim_location/')

# Write facts
fact_transactions.write \
    .mode('overwrite') \
    .format('parquet') \
    .option('compression', 'snappy') \
    .partitionBy('time_sk') \
    .save('s3://bucket/curated/facts/fact_transactions/')

fact_daily_sales.write \
    .mode('overwrite') \
    .format('parquet') \
    .option('compression', 'snappy') \
    .partitionBy('date') \
    .save('s3://bucket/curated/facts/fact_daily_sales/')
```

### Performance Metrics

| Entity | Input Size | Output Size | Processing Time |
|--------|------------|-------------|-----------------|
| dim_customers | 600 KB | 650 KB | 30s |
| dim_products | 80 KB | 90 KB | 20s |
| dim_time | - | 10 KB | 10s |
| fact_transactions | 2.5 MB | 2.8 MB | 90s |
| fact_daily_sales | - | 200 KB | 45s |

**Total Stage Time**: ~4-5 minutes

## Stage 4: Data Warehouse Loading

**Script**: Part of [`scripts/run_pipeline.sh`](../scripts/run_pipeline.sh)

### Loading Process

#### 4.1 Create Target Tables

```sql
-- Execute DDL scripts
\i sql/ddl/01_schema.sql
\i sql/ddl/02_dimensions.sql
\i sql/ddl/03_facts.sql
\i sql/ddl/04_views.sql
```

#### 4.2 COPY from S3 to Redshift

```sql
-- Load customer dimension
COPY dim_customers
FROM 's3://bucket/curated/dimensions/dim_customers/'
IAM_ROLE 'arn:aws:iam::123456789012:role/redshift-s3-role'
FORMAT AS PARQUET;

-- Load product dimension
COPY dim_products
FROM 's3://bucket/curated/dimensions/dim_products/'
IAM_ROLE 'arn:aws:iam::123456789012:role/redshift-s3-role'
FORMAT AS PARQUET;

-- Load time dimension
COPY dim_time
FROM 's3://bucket/curated/dimensions/dim_time/'
IAM_ROLE 'arn:aws:iam::123456789012:role/redshift-s3-role'
FORMAT AS PARQUET;

-- Load location dimension
COPY dim_location
FROM 's3://bucket/curated/dimensions/dim_location/'
IAM_ROLE 'arn:aws:iam::123456789012:role/redshift-s3-role'
FORMAT AS PARQUET;

-- Load transaction fact
COPY fact_transactions
FROM 's3://bucket/curated/facts/fact_transactions/'
IAM_ROLE 'arn:aws:iam::123456789012:role/redshift-s3-role'
FORMAT AS PARQUET;

-- Load daily sales fact
COPY fact_daily_sales
FROM 's3://bucket/curated/facts/fact_daily_sales/'
IAM_ROLE 'arn:aws:iam::123456789012:role/redshift-s3-role'
FORMAT AS PARQUET;
```

#### 4.3 Update Statistics

```sql
-- Analyze tables for query optimizer
ANALYZE dim_customers;
ANALYZE dim_products;
ANALYZE dim_time;
ANALYZE dim_location;
ANALYZE fact_transactions;
ANALYZE fact_daily_sales;
```

#### 4.4 Verify Data Quality

```sql
-- Check row counts
SELECT
  'dim_customers' AS table_name,
  COUNT(*) AS row_count
FROM dim_customers
UNION ALL
SELECT 'dim_products', COUNT(*) FROM dim_products
UNION ALL
SELECT 'dim_time', COUNT(*) FROM dim_time
UNION ALL
SELECT 'fact_transactions', COUNT(*) FROM fact_transactions;

-- Check for orphaned records
SELECT COUNT(*) AS orphaned_transactions
FROM fact_transactions f
LEFT JOIN dim_customers c ON f.customer_sk = c.customer_sk
WHERE c.customer_sk IS NULL;

-- Should return 0
```

### Performance Metrics

| Table | Rows | COPY Time | Analyze Time |
|-------|------|-----------|--------------|
| dim_customers | 10,000 | 5s | 2s |
| dim_products | 1,000 | 2s | 1s |
| dim_time | 365 | 1s | 1s |
| dim_location | 5,000 | 3s | 1s |
| fact_transactions | 50,000 | 15s | 5s |
| fact_daily_sales | 1,825 | 3s | 2s |

**Total Loading Time**: ~2-3 minutes

## Stage 5: Analytics Queries

**Scripts**: [`sql/analytics/`](../sql/analytics/)

### Customer Lifetime Value Analysis

**File**: [`sql/analytics/customer_ltv.sql`](../sql/analytics/customer_ltv.sql)

**Description**: Cohort analysis with cumulative LTV

**Query Highlights**:
- CTE-based cohort identification
- Window functions for cumulative metrics
- PERCENTILE_CONT for segmentation
- DATEDIFF for tenure calculations

**Execution Time**: ~2-3 seconds

**Sample Output**:
```
 cohort_month | months_since_first | customers | total_revenue | cumulative_ltv
--------------+-------------------+-----------+---------------+----------------
 2023-01-01   | 0                 | 850       | 125000.00     | 125000.00
 2023-01-01   | 1                 | 720       | 95000.00      | 220000.00
 2023-01-01   | 2                 | 680       | 89000.00      | 309000.00
```

### Sales Analysis

**File**: [`sql/analytics/sales_analysis.sql`](../sql/analytics/sales_analysis.sql)

**Description**: YoY comparisons, moving averages, trend analysis

**Query Highlights**:
- LAG/LEAD for period-over-period comparisons
- RANK/DENSE_RANK for category rankings
- Moving averages (7-day, 30-day)
- Weekend vs weekday analysis

**Execution Time**: ~1-2 seconds

### Product Recommendations

**File**: [`sql/analytics/product_recommendations.sql`](../sql/analytics/product_recommendations.sql)

**Description**: Market basket analysis, collaborative filtering

**Query Highlights**:
- Self-joins for product pairs
- Association rules (support, confidence, lift)
- Customer similarity scoring
- Recommendation ranking

**Execution Time**: ~5-8 seconds (most complex query)

## Error Handling

### Data Quality Failures

**Scenario**: Invalid customer email format

**Detection**:
```python
invalid_emails = customers_df.filter(
    ~F.col('email').rlike(r'^[\w\.-]+@[\w\.-]+\.\w+$')
)

if invalid_emails.count() > 0:
    invalid_emails.write.parquet('s3://bucket/errors/invalid_emails/')
    logger.warning(f"Found {invalid_emails.count()} invalid emails")
```

**Action**:
- Write invalid records to error zone
- Log warning with count
- Continue processing valid records

### Join Failures

**Scenario**: Transaction references non-existent customer

**Detection**:
```python
orphaned_transactions = transactions_df \
    .join(customers_df, 'customer_id', 'left_anti')

if orphaned_transactions.count() > 0:
    orphaned_transactions.write.parquet('s3://bucket/errors/orphaned_transactions/')
    logger.error(f"Found {orphaned_transactions.count()} orphaned transactions")
```

**Action**:
- Write orphaned records to error zone
- Raise error if count exceeds threshold (e.g., 1%)
- Otherwise log warning and continue

### Redshift Loading Failures

**Scenario**: COPY command fails

**Detection**:
```sql
-- Query load errors
SELECT
  starttime,
  filename,
  line_number,
  colname,
  err_reason
FROM stl_load_errors
WHERE query = pg_last_copy_id()
ORDER BY starttime DESC;
```

**Action**:
- Rollback transaction
- Log error details
- Retry with different parameters
- Alert on persistent failures

## Performance Optimization

### Glue Job Optimizations

**Enable Job Bookmarks**:
```python
job.init(args['JOB_NAME'], args)
```
- Tracks processed data
- Enables incremental processing
- Reduces redundant processing

**Partition Pruning**:
```python
# Only read last 7 days
transactions_df = spark.read.parquet(
    's3://bucket/stage/transactions/',
    pathGlobFilter='*/order_date=2024-01-*'
)
```

**Broadcast Joins** (for small dimensions):
```python
from pyspark.sql.functions import broadcast

fact = transactions_df.join(
    broadcast(dim_products),
    'product_id'
)
```

**Repartitioning**:
```python
# Repartition before expensive operations
transactions_df = transactions_df.repartition(10, 'customer_id')
```

### Redshift Optimizations

**Distribution Keys**:
```sql
-- Co-locate customer transactions
CREATE TABLE fact_transactions (
    ...
) DISTSTYLE KEY DISTKEY(customer_sk);

CREATE TABLE dim_customers (
    ...
) DISTSTYLE KEY DISTKEY(customer_sk);
```

**Sort Keys**:
```sql
-- Optimize date filtering
CREATE TABLE fact_transactions (
    ...
) SORTKEY(order_timestamp);
```

**Materialized Views**:
```sql
CREATE MATERIALIZED VIEW mv_daily_sales AS
SELECT
  DATE(order_timestamp) AS order_date,
  SUM(net_amount) AS daily_revenue,
  COUNT(DISTINCT customer_sk) AS daily_customers
FROM fact_transactions
GROUP BY 1;
```

**Vacuum and Analyze**:
```sql
-- Regular maintenance
VACUUM fact_transactions;
ANALYZE fact_transactions;
```

## Monitoring & Observability

### CloudWatch Metrics

**Glue Job Metrics**:
- `glue.driver.aggregate.numCompletedTasks`
- `glue.driver.aggregate.elapsedTime`
- `glue.driver.jvm.heap.usage`

**Redshift Metrics**:
- `CPUUtilization`
- `DatabaseConnections`
- `PercentageDiskSpaceUsed`
- `ReadLatency` / `WriteLatency`

**S3 Metrics**:
- `BucketSizeBytes`
- `NumberOfObjects`

### Logging

**Glue Job Logs**:
```bash
# View logs in real-time
aws logs tail /aws-glue/jobs/output --follow --filter-pattern "ERROR"
```

**Redshift Query Logs**:
```sql
-- View query history
SELECT
  query,
  TRIM(querytxt) AS sql_text,
  starttime,
  endtime,
  DATEDIFF(seconds, starttime, endtime) AS duration_seconds
FROM stl_query
WHERE userid > 1
ORDER BY starttime DESC
LIMIT 10;
```

### Alerting

**CloudWatch Alarms**:
- Glue job failures
- Redshift disk space > 80%
- Query execution time > threshold
- Data quality check failures

**SNS Notifications**:
```bash
# Subscribe to alerts
aws sns subscribe \
  --topic-arn arn:aws:sns:us-east-1:123456789012:pipeline-alerts \
  --protocol email \
  --notification-endpoint your-email@example.com
```

## Related Documentation

- [Architecture Overview](architecture.md)
- [Setup Guide](setup_guide.md)
- [API Documentation](api/)
- [Project README](../README.md)

## References

- [AWS Glue Best Practices](https://docs.aws.amazon.com/glue/latest/dg/best-practices.html)
- [Apache Spark Performance Tuning](https://spark.apache.org/docs/latest/tuning.html)
- [Amazon Redshift Performance](https://docs.aws.amazon.com/redshift/latest/dg/c_challenges_achieving_high_performance_queries.html)
