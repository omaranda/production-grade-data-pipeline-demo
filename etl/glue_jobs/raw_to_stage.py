"""
AWS Glue Job: Raw to Stage
Transforms raw data to stage layer with cleansing and validation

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
logger.info(f"Input path: {args['INPUT_PATH']}")
logger.info(f"Output path: {args['OUTPUT_PATH']}")

# Read raw data from S3
try:
    # Read customers
    logger.info("Reading customer data...")
    customers_df = spark.read.csv(
        f"{args['INPUT_PATH']}/customers/",
        header=True,
        inferSchema=True
    )

    # Cleanse customer data
    logger.info("Cleansing customer data...")
    customers_clean = customers_df \
        .dropDuplicates(['customer_id']) \
        .filter(F.col('customer_id').isNotNull()) \
        .filter(F.col('email').isNotNull()) \
        .withColumn('email', F.lower(F.col('email'))) \
        .withColumn('customer_name', F.trim(F.col('customer_name'))) \
        .withColumn('processed_at', F.current_timestamp()) \
        .withColumn('data_quality_score', F.lit(1.0))

    logger.info(f"Customers: Raw={customers_df.count()}, Clean={customers_clean.count()}")

    # Read products
    logger.info("Reading product data...")
    products_df = spark.read.csv(
        f"{args['INPUT_PATH']}/products/",
        header=True,
        inferSchema=True
    )

    # Cleanse product data
    logger.info("Cleansing product data...")
    products_clean = products_df \
        .dropDuplicates(['product_id']) \
        .filter(F.col('product_id').isNotNull()) \
        .filter(F.col('price') > 0) \
        .withColumn('product_name', F.trim(F.col('product_name'))) \
        .withColumn('processed_at', F.current_timestamp()) \
        .withColumn('data_quality_score', F.lit(1.0))

    logger.info(f"Products: Raw={products_df.count()}, Clean={products_clean.count()}")

    # Read transactions
    logger.info("Reading transaction data...")
    transactions_df = spark.read.csv(
        f"{args['INPUT_PATH']}/transactions/",
        header=True,
        inferSchema=True
    )

    # Cleanse transaction data
    logger.info("Cleansing transaction data...")
    transactions_clean = transactions_df \
        .dropDuplicates(['order_id']) \
        .filter(F.col('order_id').isNotNull()) \
        .filter(F.col('customer_id').isNotNull()) \
        .filter(F.col('product_id').isNotNull()) \
        .filter(F.col('net_amount') > 0) \
        .withColumn('processed_at', F.current_timestamp()) \
        .withColumn('data_quality_score', F.lit(1.0))

    logger.info(f"Transactions: Raw={transactions_df.count()}, Clean={transactions_clean.count()}")

    # Write to stage layer (Parquet format)
    logger.info("Writing customer data to stage...")
    customers_clean.write \
        .mode('overwrite') \
        .partitionBy('is_active') \
        .parquet(f"{args['OUTPUT_PATH']}/customers/")

    logger.info("Writing product data to stage...")
    products_clean.write \
        .mode('overwrite') \
        .partitionBy('category') \
        .parquet(f"{args['OUTPUT_PATH']}/products/")

    logger.info("Writing transaction data to stage...")
    transactions_clean.write \
        .mode('overwrite') \
        .partitionBy('order_date') \
        .parquet(f"{args['OUTPUT_PATH']}/transactions/")

    logger.info("Stage layer transformation completed successfully")

except Exception as e:
    logger.error(f"Job failed with error: {str(e)}")
    raise

# Commit job
job.commit()
