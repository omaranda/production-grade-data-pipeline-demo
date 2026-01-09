-- ============================================================================
-- Analytical Views
-- Simplified views for common business queries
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

-- View: Transaction Details (Denormalized for easy analysis)
CREATE OR REPLACE VIEW vw_transaction_details AS
SELECT
    f.transaction_sk,
    f.order_id,
    f.order_timestamp,
    t.date AS order_date,
    t.day_name,
    t.month_name,
    t.year,
    t.quarter,
    c.customer_id,
    c.customer_name,
    c.email,
    c.city,
    c.state,
    c.customer_segment,
    p.product_id,
    p.product_name,
    p.category,
    p.brand,
    p.price AS current_price,
    f.quantity,
    f.unit_price,
    f.order_amount,
    f.discount_amount,
    f.tax_amount,
    f.net_amount,
    f.payment_method,
    f.status
FROM fact_transactions f
INNER JOIN dim_customers c ON f.customer_sk = c.customer_sk
INNER JOIN dim_products p ON f.product_sk = p.product_sk
INNER JOIN dim_time t ON f.time_sk = t.time_sk
WHERE c.is_current = TRUE
  AND p.is_current = TRUE;

COMMENT ON VIEW vw_transaction_details IS 'Denormalized view of transactions with all dimension attributes';


-- View: Customer Summary
CREATE OR REPLACE VIEW vw_customer_summary AS
SELECT
    c.customer_id,
    c.customer_name,
    c.email,
    c.city,
    c.state,
    c.customer_segment,
    COUNT(DISTINCT f.order_id) AS total_orders,
    SUM(f.net_amount) AS lifetime_value,
    AVG(f.net_amount) AS avg_order_value,
    MIN(f.order_timestamp) AS first_order_date,
    MAX(f.order_timestamp) AS last_order_date,
    DATEDIFF(day, MAX(f.order_timestamp), GETDATE()) AS days_since_last_order
FROM dim_customers c
LEFT JOIN fact_transactions f ON c.customer_sk = f.customer_sk
WHERE c.is_current = TRUE
GROUP BY 1, 2, 3, 4, 5, 6;

COMMENT ON VIEW vw_customer_summary IS 'Summary metrics for each customer';


-- View: Product Performance
CREATE OR REPLACE VIEW vw_product_performance AS
SELECT
    p.product_id,
    p.product_name,
    p.category,
    p.brand,
    p.price,
    COUNT(DISTINCT f.order_id) AS total_orders,
    SUM(f.quantity) AS total_quantity_sold,
    SUM(f.net_amount) AS total_revenue,
    AVG(f.net_amount) AS avg_order_value,
    RANK() OVER (PARTITION BY p.category ORDER BY SUM(f.net_amount) DESC) AS category_rank
FROM dim_products p
LEFT JOIN fact_transactions f ON p.product_sk = f.product_sk
WHERE p.is_current = TRUE
GROUP BY 1, 2, 3, 4, 5;

COMMENT ON VIEW vw_product_performance IS 'Product performance metrics with category rankings';


-- View: Daily Sales Summary
CREATE OR REPLACE VIEW vw_daily_sales_summary AS
SELECT
    t.date,
    t.day_name,
    t.month_name,
    t.year,
    t.is_weekend,
    COUNT(DISTINCT f.order_id) AS order_count,
    COUNT(DISTINCT f.customer_sk) AS unique_customers,
    SUM(f.net_amount) AS total_revenue,
    AVG(f.net_amount) AS avg_order_value,
    SUM(f.quantity) AS total_items_sold
FROM dim_time t
LEFT JOIN fact_transactions f ON t.time_sk = f.time_sk
GROUP BY 1, 2, 3, 4, 5;

COMMENT ON VIEW vw_daily_sales_summary IS 'Daily sales aggregations';
