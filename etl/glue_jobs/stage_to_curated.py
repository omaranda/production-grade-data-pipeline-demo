"""
AWS Glue Job: Stage to Curated
Transforms stage data to curated layer with star schema modeling

Copyright 2024 Omar Miranda

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
"""

import sys
from awsglue.transforms import *
from awsglue.utils import getResolvedOptions
from pyspark.context import SparkContext
from awsglue.context import GlueContext
from awsglue.job import Job
from pyspark.sql import functions as F
from pyspark.sql import Window
from pyspark.sql.types import *

# Initialize Glue context
args = getResolvedOptions(sys.argv, ['JOB_NAME', 'INPUT_PATH', 'OUTPUT_PATH'])
sc = SparkContext()
glueContext = GlueContext(sc)
spark = glueContext.spark_session
job = Job(glueContext)
job.init(args['JOB_NAME'], args)

logger = glueContext.get_logger()
logger.info(f"Starting job: {args['JOB_NAME']}")

try:
    # Read stage data
    logger.info("Reading stage data...")
    customers_df = spark.read.parquet(f"{args['INPUT_PATH']}/customers/")
    products_df = spark.read.parquet(f"{args['INPUT_PATH']}/products/")
    transactions_df = spark.read.parquet(f"{args['INPUT_PATH']}/transactions/")

    # Create dimension tables with surrogate keys
    logger.info("Creating dimension tables...")

    # Dimension: Customers
    dim_customers = customers_df \
        .withColumn('customer_sk', F.monotonically_increasing_id()) \
        .withColumn('effective_start_date', F.col('signup_date')) \
        .withColumn('effective_end_date', F.lit(None).cast(DateType())) \
        .withColumn('is_current', F.lit(True)) \
        .select(
            'customer_sk',
            'customer_id',
            'customer_name',
            'email',
            'city',
            'state',
            'customer_segment',
            'effective_start_date',
            'effective_end_date',
            'is_current'
        )

    # Dimension: Products
    dim_products = products_df \
        .withColumn('product_sk', F.monotonically_increasing_id()) \
        .withColumn('effective_start_date', F.current_date()) \
        .withColumn('effective_end_date', F.lit(None).cast(DateType())) \
        .withColumn('is_current', F.lit(True)) \
        .select(
            'product_sk',
            'product_id',
            'product_name',
            'category',
            'brand',
            'price',
            'effective_start_date',
            'effective_end_date',
            'is_current'
        )

    # Dimension: Time
    logger.info("Creating time dimension...")
    time_df = transactions_df \
        .select('order_date') \
        .distinct() \
        .withColumn('date', F.to_date('order_date')) \
        .withColumn('time_sk', F.unix_timestamp('date')) \
        .withColumn('day_of_week', F.dayofweek('date')) \
        .withColumn('day_name', F.date_format('date', 'EEEE')) \
        .withColumn('month', F.month('date')) \
        .withColumn('month_name', F.date_format('date', 'MMMM')) \
        .withColumn('quarter', F.quarter('date')) \
        .withColumn('year', F.year('date')) \
        .withColumn('is_weekend', F.when(F.col('day_of_week').isin([1, 7]), True).otherwise(False)) \
        .select('time_sk', 'date', 'day_of_week', 'day_name',
                'month', 'month_name', 'quarter', 'year', 'is_weekend')

    # Create fact table
    logger.info("Creating fact table...")

    # Join transactions with dimensions to get surrogate keys
    fact_transactions = transactions_df \
        .join(dim_customers.select('customer_sk', 'customer_id'), 'customer_id', 'inner') \
        .join(dim_products.select('product_sk', 'product_id'), 'product_id', 'inner') \
        .join(time_df.select('time_sk', 'date'),
              transactions_df['order_date'] == time_df['date'], 'inner') \
        .withColumn('transaction_sk', F.monotonically_increasing_id()) \
        .select(
            'transaction_sk',
            'order_id',
            'customer_sk',
            'product_sk',
            'time_sk',
            'order_timestamp',
            'quantity',
            'order_amount',
            'discount_amount',
            'net_amount',
            'payment_method',
            'status'
        )

    # Create aggregate tables
    logger.info("Creating aggregate tables...")

    # Daily sales by category
    agg_daily_sales = fact_transactions \
        .join(dim_products.select('product_sk', 'category'), 'product_sk') \
        .join(time_df.select('time_sk', 'date'), 'time_sk') \
        .groupBy('date', 'category') \
        .agg(
            F.count('order_id').alias('order_count'),
            F.sum('net_amount').alias('total_revenue'),
            F.avg('net_amount').alias('avg_order_value'),
            F.sum('quantity').alias('total_quantity')
        )

    # Customer lifetime value
    agg_customer_ltv = fact_transactions \
        .join(dim_customers.select('customer_sk', 'customer_id'), 'customer_sk') \
        .groupBy('customer_id') \
        .agg(
            F.count('order_id').alias('total_orders'),
            F.sum('net_amount').alias('lifetime_value'),
            F.avg('net_amount').alias('avg_order_value'),
            F.max('order_timestamp').alias('last_order_date')
        )

    # Write curated data
    logger.info("Writing dimension tables...")
    dim_customers.write.mode('overwrite').parquet(f"{args['OUTPUT_PATH']}/dimensions/dim_customers/")
    dim_products.write.mode('overwrite').parquet(f"{args['OUTPUT_PATH']}/dimensions/dim_products/")
    time_df.write.mode('overwrite').parquet(f"{args['OUTPUT_PATH']}/dimensions/dim_time/")

    logger.info("Writing fact tables...")
    fact_transactions.write.mode('overwrite') \
        .partitionBy('status') \
        .parquet(f"{args['OUTPUT_PATH']}/facts/fact_transactions/")

    logger.info("Writing aggregate tables...")
    agg_daily_sales.write.mode('overwrite') \
        .partitionBy('category') \
        .parquet(f"{args['OUTPUT_PATH']}/aggregates/daily_sales/")

    agg_customer_ltv.write.mode('overwrite') \
        .parquet(f"{args['OUTPUT_PATH']}/aggregates/customer_ltv/")

    logger.info("Curated layer transformation completed successfully")
    logger.info(f"Dimensions - Customers: {dim_customers.count()}, Products: {dim_products.count()}, Time: {time_df.count()}")
    logger.info(f"Facts - Transactions: {fact_transactions.count()}")

except Exception as e:
    logger.error(f"Job failed with error: {str(e)}")
    raise

# Commit job
job.commit()
