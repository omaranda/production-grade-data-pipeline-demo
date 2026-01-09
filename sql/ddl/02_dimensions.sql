-- ============================================================================
-- Dimension Tables - Star Schema Design
-- Implements Slowly Changing Dimensions (Type 2) where applicable
--
-- Copyright 2024 Omar Miranda
--
-- Licensed under the Apache License, Version 2.0 (the "License");
-- you may not use this file except in compliance with the License.
-- You may obtain a copy of the License at
--
--     http://www.apache.org/licenses/LICENSE-2.0
--
-- Unless required by applicable law or agreed to in writing, software
-- distributed under the License is distributed on an "AS IS" BASIS,
-- WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
-- See the License for the specific language governing permissions and
-- limitations under the License.
-- ============================================================================

SET search_path TO analytics;

-- Dimension: Customers (SCD Type 2)
CREATE TABLE IF NOT EXISTS dim_customers (
    customer_sk BIGINT IDENTITY(1,1) PRIMARY KEY,
    customer_id VARCHAR(50) NOT NULL,
    customer_name VARCHAR(255),
    email VARCHAR(255),
    phone VARCHAR(50),
    address VARCHAR(500),
    city VARCHAR(100),
    state VARCHAR(50),
    zip_code VARCHAR(20),
    country VARCHAR(50) DEFAULT 'USA',
    customer_segment VARCHAR(50),
    lifetime_value DECIMAL(12,2),
    is_active BOOLEAN DEFAULT TRUE,
    effective_start_date DATE NOT NULL,
    effective_end_date DATE,
    is_current BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT GETDATE(),
    updated_at TIMESTAMP DEFAULT GETDATE()
)
DISTSTYLE KEY
DISTKEY(customer_sk)
SORTKEY(customer_sk, effective_start_date);

COMMENT ON TABLE dim_customers IS 'Customer dimension with SCD Type 2 for historical tracking';


-- Dimension: Products (SCD Type 2)
CREATE TABLE IF NOT EXISTS dim_products (
    product_sk BIGINT IDENTITY(1,1) PRIMARY KEY,
    product_id VARCHAR(50) NOT NULL,
    product_name VARCHAR(255),
    category VARCHAR(100),
    subcategory VARCHAR(100),
    brand VARCHAR(100),
    price DECIMAL(10,2),
    cost DECIMAL(10,2),
    supplier VARCHAR(255),
    sku VARCHAR(100),
    is_active BOOLEAN DEFAULT TRUE,
    effective_start_date DATE NOT NULL,
    effective_end_date DATE,
    is_current BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT GETDATE(),
    updated_at TIMESTAMP DEFAULT GETDATE()
)
DISTSTYLE KEY
DISTKEY(product_sk)
SORTKEY(product_sk, effective_start_date);

COMMENT ON TABLE dim_products IS 'Product dimension with SCD Type 2 for price history';


-- Dimension: Time
CREATE TABLE IF NOT EXISTS dim_time (
    time_sk BIGINT PRIMARY KEY,
    date DATE NOT NULL UNIQUE,
    day_of_week INTEGER,
    day_name VARCHAR(20),
    day_of_month INTEGER,
    day_of_year INTEGER,
    week_of_year INTEGER,
    month INTEGER,
    month_name VARCHAR(20),
    quarter INTEGER,
    year INTEGER,
    is_weekend BOOLEAN,
    is_holiday BOOLEAN DEFAULT FALSE,
    fiscal_year INTEGER,
    fiscal_quarter INTEGER
)
DISTSTYLE ALL
SORTKEY(date);

COMMENT ON TABLE dim_time IS 'Time dimension for date-based analytics';


-- Dimension: Location (if needed for geographic analysis)
CREATE TABLE IF NOT EXISTS dim_location (
    location_sk BIGINT IDENTITY(1,1) PRIMARY KEY,
    city VARCHAR(100),
    state VARCHAR(50),
    state_code VARCHAR(2),
    zip_code VARCHAR(20),
    country VARCHAR(50),
    region VARCHAR(50),
    latitude DECIMAL(10,7),
    longitude DECIMAL(10,7),
    timezone VARCHAR(50)
)
DISTSTYLE ALL
SORTKEY(state, city);

COMMENT ON TABLE dim_location IS 'Location dimension for geographic analysis';


-- Create indexes for faster lookups
CREATE INDEX idx_customers_id ON dim_customers(customer_id);
CREATE INDEX idx_customers_current ON dim_customers(is_current) WHERE is_current = TRUE;
CREATE INDEX idx_products_id ON dim_products(product_id);
CREATE INDEX idx_products_current ON dim_products(is_current) WHERE is_current = TRUE;
