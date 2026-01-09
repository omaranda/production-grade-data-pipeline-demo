-- ============================================================================
-- Sales Analysis with Time Intelligence
-- Demonstrates: Window Functions, LAG/LEAD, Year-over-Year comparisons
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

-- Daily Sales with YoY and MoM Comparisons
WITH daily_sales AS (
    SELECT
        t.date,
        t.year,
        t.month,
        t.quarter,
        t.day_name,
        t.is_weekend,
        COUNT(DISTINCT f.order_id) AS order_count,
        COUNT(DISTINCT f.customer_sk) AS unique_customers,
        SUM(f.net_amount) AS daily_revenue,
        AVG(f.net_amount) AS avg_order_value,
        SUM(f.quantity) AS total_items
    FROM fact_transactions f
    INNER JOIN dim_time t ON f.time_sk = t.time_sk
    WHERE f.status = 'Completed'
    GROUP BY 1, 2, 3, 4, 5, 6
),
sales_with_comparisons AS (
    SELECT
        date,
        year,
        month,
        quarter,
        day_name,
        is_weekend,
        order_count,
        unique_customers,
        daily_revenue,
        avg_order_value,
        total_items,
        -- Year-over-Year comparison
        LAG(daily_revenue, 365) OVER (ORDER BY date) AS revenue_ly,
        daily_revenue - LAG(daily_revenue, 365) OVER (ORDER BY date) AS revenue_yoy_change,
        ROUND(100.0 * (daily_revenue - LAG(daily_revenue, 365) OVER (ORDER BY date))
            / NULLIF(LAG(daily_revenue, 365) OVER (ORDER BY date), 0), 2) AS revenue_yoy_pct,
        -- Month-over-Month comparison
        LAG(daily_revenue, 30) OVER (ORDER BY date) AS revenue_lm,
        daily_revenue - LAG(daily_revenue, 30) OVER (ORDER BY date) AS revenue_mom_change,
        -- 7-day moving average
        AVG(daily_revenue) OVER (
            ORDER BY date
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ) AS revenue_7day_ma,
        -- 30-day moving average
        AVG(daily_revenue) OVER (
            ORDER BY date
            ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
        ) AS revenue_30day_ma
    FROM daily_sales
)
SELECT
    date,
    year,
    month,
    quarter,
    day_name,
    is_weekend,
    order_count,
    unique_customers,
    ROUND(daily_revenue, 2) AS daily_revenue,
    ROUND(avg_order_value, 2) AS avg_order_value,
    total_items,
    ROUND(revenue_ly, 2) AS revenue_ly,
    ROUND(revenue_yoy_change, 2) AS revenue_yoy_change,
    revenue_yoy_pct,
    ROUND(revenue_7day_ma, 2) AS revenue_7day_ma,
    ROUND(revenue_30day_ma, 2) AS revenue_30day_ma
FROM sales_with_comparisons
ORDER BY date DESC
LIMIT 90;  -- Last 90 days


-- Sales by Category with Rankings
WITH category_sales AS (
    SELECT
        p.category,
        p.brand,
        t.year,
        t.month,
        COUNT(DISTINCT f.order_id) AS order_count,
        SUM(f.net_amount) AS total_revenue,
        SUM(f.quantity) AS total_quantity,
        COUNT(DISTINCT f.customer_sk) AS unique_customers
    FROM fact_transactions f
    INNER JOIN dim_products p ON f.product_sk = p.product_sk
    INNER JOIN dim_time t ON f.time_sk = t.time_sk
    WHERE p.is_current = TRUE
      AND f.status = 'Completed'
    GROUP BY 1, 2, 3, 4
),
ranked_categories AS (
    SELECT
        category,
        brand,
        year,
        month,
        order_count,
        total_revenue,
        total_quantity,
        unique_customers,
        RANK() OVER (PARTITION BY year, month ORDER BY total_revenue DESC) AS revenue_rank,
        DENSE_RANK() OVER (PARTITION BY category, year ORDER BY total_revenue DESC) AS brand_rank_in_category,
        ROUND(100.0 * total_revenue / SUM(total_revenue) OVER (PARTITION BY year, month), 2) AS revenue_share_pct,
        ROUND(total_revenue / COUNT(*) OVER (PARTITION BY year, month), 2) AS avg_category_revenue
    FROM category_sales
)
SELECT
    year,
    month,
    category,
    brand,
    revenue_rank,
    brand_rank_in_category,
    order_count,
    ROUND(total_revenue, 2) AS total_revenue,
    revenue_share_pct,
    unique_customers,
    ROUND(total_revenue / NULLIF(unique_customers, 0), 2) AS revenue_per_customer
FROM ranked_categories
WHERE revenue_rank <= 10  -- Top 10 categories by revenue
ORDER BY year DESC, month DESC, revenue_rank;


-- Weekend vs Weekday Sales Analysis
SELECT
    t.year,
    t.month,
    CASE WHEN t.is_weekend THEN 'Weekend' ELSE 'Weekday' END AS day_type,
    COUNT(DISTINCT t.date) AS num_days,
    COUNT(DISTINCT f.order_id) AS total_orders,
    SUM(f.net_amount) AS total_revenue,
    ROUND(SUM(f.net_amount) / COUNT(DISTINCT t.date), 2) AS avg_daily_revenue,
    ROUND(AVG(f.net_amount), 2) AS avg_order_value,
    COUNT(DISTINCT f.customer_sk) AS unique_customers
FROM fact_transactions f
INNER JOIN dim_time t ON f.time_sk = t.time_sk
WHERE f.status = 'Completed'
GROUP BY 1, 2, 3
ORDER BY 1 DESC, 2 DESC, 3;
