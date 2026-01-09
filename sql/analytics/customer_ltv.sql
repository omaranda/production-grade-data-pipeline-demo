-- ============================================================================
-- Customer Lifetime Value Analysis with Cohort Analysis
-- Demonstrates: CTEs, Window Functions, Aggregations, Date Math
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

-- Customer LTV with Cohort Analysis
WITH customer_cohorts AS (
    -- Identify customer cohorts based on first purchase month
    SELECT
        c.customer_id,
        c.customer_name,
        c.customer_segment,
        DATE_TRUNC('month', MIN(f.order_timestamp)) AS cohort_month,
        DATE_TRUNC('month', f.order_timestamp) AS order_month,
        SUM(f.net_amount) AS revenue,
        COUNT(DISTINCT f.order_id) AS order_count
    FROM fact_transactions f
    INNER JOIN dim_customers c ON f.customer_sk = c.customer_sk
    WHERE c.is_current = TRUE
      AND f.status = 'Completed'
    GROUP BY 1, 2, 3, 4, 5
),
cohort_metrics AS (
    -- Calculate metrics by cohort and months since first purchase
    SELECT
        cohort_month,
        DATEDIFF(month, cohort_month, order_month) AS months_since_first,
        COUNT(DISTINCT customer_id) AS active_customers,
        SUM(revenue) AS total_revenue,
        AVG(revenue) AS avg_revenue_per_customer,
        SUM(order_count) AS total_orders
    FROM customer_cohorts
    GROUP BY 1, 2
),
cohort_with_cumulative AS (
    -- Add cumulative metrics
    SELECT
        cohort_month,
        months_since_first,
        active_customers,
        total_revenue,
        avg_revenue_per_customer,
        total_orders,
        SUM(total_revenue) OVER (
            PARTITION BY cohort_month
            ORDER BY months_since_first
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS cumulative_ltv,
        FIRST_VALUE(active_customers) OVER (
            PARTITION BY cohort_month
            ORDER BY months_since_first
            ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
        ) AS cohort_size,
        ROUND(100.0 * active_customers / FIRST_VALUE(active_customers) OVER (
            PARTITION BY cohort_month
            ORDER BY months_since_first
            ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
        ), 2) AS retention_rate
    FROM cohort_metrics
)
SELECT
    cohort_month,
    months_since_first,
    cohort_size,
    active_customers,
    retention_rate,
    total_orders,
    total_revenue,
    ROUND(avg_revenue_per_customer, 2) AS avg_revenue_per_customer,
    ROUND(cumulative_ltv, 2) AS cumulative_ltv,
    ROUND(cumulative_ltv / cohort_size, 2) AS ltv_per_customer
FROM cohort_with_cumulative
ORDER BY cohort_month, months_since_first;


-- Customer Segmentation by LTV
WITH customer_ltv AS (
    SELECT
        c.customer_id,
        c.customer_name,
        c.customer_segment,
        COUNT(DISTINCT f.order_id) AS total_orders,
        SUM(f.net_amount) AS lifetime_value,
        AVG(f.net_amount) AS avg_order_value,
        MIN(f.order_timestamp) AS first_order_date,
        MAX(f.order_timestamp) AS last_order_date,
        DATEDIFF(day, MIN(f.order_timestamp), MAX(f.order_timestamp)) AS customer_lifespan_days
    FROM dim_customers c
    INNER JOIN fact_transactions f ON c.customer_sk = f.customer_sk
    WHERE c.is_current = TRUE
      AND f.status = 'Completed'
    GROUP BY 1, 2, 3
),
ltv_quartiles AS (
    SELECT
        *,
        NTILE(4) OVER (ORDER BY lifetime_value) AS ltv_quartile,
        CASE
            WHEN lifetime_value >= PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY lifetime_value) OVER ()
                THEN 'Top 10%'
            WHEN lifetime_value >= PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY lifetime_value) OVER ()
                THEN 'Top 25%'
            WHEN lifetime_value >= PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY lifetime_value) OVER ()
                THEN 'Top 50%'
            ELSE 'Bottom 50%'
        END AS ltv_segment
    FROM customer_ltv
)
SELECT
    ltv_segment,
    COUNT(*) AS customer_count,
    ROUND(AVG(lifetime_value), 2) AS avg_ltv,
    ROUND(MIN(lifetime_value), 2) AS min_ltv,
    ROUND(MAX(lifetime_value), 2) AS max_ltv,
    ROUND(AVG(total_orders), 1) AS avg_orders,
    ROUND(AVG(avg_order_value), 2) AS avg_order_value
FROM ltv_quartiles
GROUP BY 1
ORDER BY 2 DESC;
