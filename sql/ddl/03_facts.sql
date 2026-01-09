-- ============================================================================
-- Fact Tables - Star Schema Design
-- Transaction fact table with foreign keys to dimensions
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

-- Fact: Transactions (Primary fact table)
CREATE TABLE IF NOT EXISTS fact_transactions (
    transaction_sk BIGINT IDENTITY(1,1) PRIMARY KEY,
    order_id VARCHAR(50) NOT NULL UNIQUE,
    customer_sk BIGINT NOT NULL,
    product_sk BIGINT NOT NULL,
    time_sk BIGINT NOT NULL,
    order_timestamp TIMESTAMP NOT NULL,
    quantity INTEGER NOT NULL,
    unit_price DECIMAL(10,2),
    order_amount DECIMAL(12,2),
    discount_amount DECIMAL(12,2) DEFAULT 0,
    tax_amount DECIMAL(12,2) DEFAULT 0,
    net_amount DECIMAL(12,2) NOT NULL,
    payment_method VARCHAR(50),
    status VARCHAR(50),
    created_at TIMESTAMP DEFAULT GETDATE(),
    FOREIGN KEY (customer_sk) REFERENCES dim_customers(customer_sk),
    FOREIGN KEY (product_sk) REFERENCES dim_products(product_sk),
    FOREIGN KEY (time_sk) REFERENCES dim_time(time_sk)
)
DISTSTYLE KEY
DISTKEY(customer_sk)
SORTKEY(order_timestamp, customer_sk);

COMMENT ON TABLE fact_transactions IS 'Transaction fact table containing order details';


-- Fact: Daily Snapshot (Aggregate fact table)
CREATE TABLE IF NOT EXISTS fact_daily_sales (
    daily_sales_sk BIGINT IDENTITY(1,1) PRIMARY KEY,
    time_sk BIGINT NOT NULL,
    product_sk BIGINT NOT NULL,
    order_count INTEGER,
    total_quantity INTEGER,
    total_revenue DECIMAL(12,2),
    total_discount DECIMAL(12,2),
    avg_order_value DECIMAL(12,2),
    unique_customers INTEGER,
    created_at TIMESTAMP DEFAULT GETDATE(),
    FOREIGN KEY (time_sk) REFERENCES dim_time(time_sk),
    FOREIGN KEY (product_sk) REFERENCES dim_products(product_sk)
)
DISTSTYLE KEY
DISTKEY(product_sk)
SORTKEY(time_sk, product_sk);

COMMENT ON TABLE fact_daily_sales IS 'Daily aggregated sales metrics by product';


-- Create indexes for query performance
CREATE INDEX idx_transactions_customer ON fact_transactions(customer_sk);
CREATE INDEX idx_transactions_product ON fact_transactions(product_sk);
CREATE INDEX idx_transactions_time ON fact_transactions(time_sk);
CREATE INDEX idx_transactions_status ON fact_transactions(status);
CREATE INDEX idx_transactions_date ON fact_transactions(order_timestamp);
