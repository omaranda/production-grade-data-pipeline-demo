-- ============================================================================
-- Product Recommendation Engine using SQL
-- Demonstrates: Self-joins, Market Basket Analysis, Association Rules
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

-- Market Basket Analysis: Frequently Bought Together
WITH order_products AS (
    -- Get all products per order
    SELECT
        f.order_id,
        p.product_id,
        p.product_name,
        p.category
    FROM fact_transactions f
    INNER JOIN dim_products p ON f.product_sk = p.product_sk
    WHERE p.is_current = TRUE
      AND f.status = 'Completed'
),
product_pairs AS (
    -- Self-join to find product pairs bought together
    SELECT
        a.product_id AS product_a_id,
        a.product_name AS product_a_name,
        a.category AS product_a_category,
        b.product_id AS product_b_id,
        b.product_name AS product_b_name,
        b.category AS product_b_category,
        COUNT(DISTINCT a.order_id) AS times_bought_together
    FROM order_products a
    INNER JOIN order_products b
        ON a.order_id = b.order_id
        AND a.product_id < b.product_id  -- Avoid duplicates and self-pairs
    GROUP BY 1, 2, 3, 4, 5, 6
    HAVING COUNT(DISTINCT a.order_id) >= 5  -- At least 5 co-occurrences
),
product_stats AS (
    -- Calculate individual product purchase counts
    SELECT
        product_id,
        COUNT(DISTINCT order_id) AS total_orders
    FROM order_products
    GROUP BY 1
),
association_rules AS (
    -- Calculate support, confidence, and lift
    SELECT
        pp.product_a_id,
        pp.product_a_name,
        pp.product_b_id,
        pp.product_b_name,
        pp.times_bought_together,
        psa.total_orders AS product_a_orders,
        psb.total_orders AS product_b_orders,
        -- Support: How often both products appear together
        ROUND(100.0 * pp.times_bought_together / COUNT(DISTINCT op.order_id), 4) AS support_pct,
        -- Confidence: Given product A, probability of buying product B
        ROUND(100.0 * pp.times_bought_together / psa.total_orders, 2) AS confidence_a_to_b,
        -- Lift: How much more likely to buy B when buying A vs. random
        ROUND(
            (1.0 * pp.times_bought_together / psa.total_orders) /
            (1.0 * psb.total_orders / COUNT(DISTINCT op.order_id)),
            2
        ) AS lift_a_to_b
    FROM product_pairs pp
    INNER JOIN product_stats psa ON pp.product_a_id = psa.product_id
    INNER JOIN product_stats psb ON pp.product_b_id = psb.product_id
    CROSS JOIN (SELECT COUNT(DISTINCT order_id) AS order_count FROM order_products) op
)
SELECT
    product_a_name,
    product_b_name,
    times_bought_together,
    support_pct,
    confidence_a_to_b,
    lift_a_to_b,
    CASE
        WHEN lift_a_to_b >= 3 THEN 'Very Strong'
        WHEN lift_a_to_b >= 2 THEN 'Strong'
        WHEN lift_a_to_b >= 1.5 THEN 'Moderate'
        ELSE 'Weak'
    END AS association_strength
FROM association_rules
WHERE lift_a_to_b > 1  -- Only positive associations
ORDER BY lift_a_to_b DESC, times_bought_together DESC
LIMIT 50;


-- Collaborative Filtering: Customers who bought X also bought Y
WITH customer_products AS (
    SELECT
        c.customer_id,
        p.product_id,
        p.product_name,
        p.category,
        COUNT(*) AS purchase_count
    FROM fact_transactions f
    INNER JOIN dim_customers c ON f.customer_sk = c.customer_sk
    INNER JOIN dim_products p ON f.product_sk = p.product_sk
    WHERE c.is_current = TRUE
      AND p.is_current = TRUE
      AND f.status = 'Completed'
    GROUP BY 1, 2, 3, 4
)
SELECT
    base.product_name AS if_customer_bought,
    rec.product_name AS recommend_product,
    rec.category AS recommend_category,
    COUNT(DISTINCT base.customer_id) AS shared_customers,
    ROUND(AVG(rec.purchase_count), 1) AS avg_times_purchased,
    RANK() OVER (
        PARTITION BY base.product_name
        ORDER BY COUNT(DISTINCT base.customer_id) DESC
    ) AS recommendation_rank
FROM customer_products base
INNER JOIN customer_products rec
    ON base.customer_id = rec.customer_id
    AND base.product_id != rec.product_id
GROUP BY 1, 2, 3
HAVING COUNT(DISTINCT base.customer_id) >= 10  -- At least 10 shared customers
ORDER BY 1, 6
LIMIT 100;


-- Similar Products based on Purchase Patterns
WITH product_customer_matrix AS (
    SELECT
        p.product_id,
        p.product_name,
        p.category,
        COUNT(DISTINCT f.customer_sk) AS customer_count
    FROM fact_transactions f
    INNER JOIN dim_products p ON f.product_sk = p.product_sk
    WHERE p.is_current = TRUE
      AND f.status = 'Completed'
    GROUP BY 1, 2, 3
),
product_similarity AS (
    SELECT
        a.product_id AS product_a_id,
        a.product_name AS product_a_name,
        b.product_id AS product_b_id,
        b.product_name AS product_b_name,
        -- Calculate overlap coefficient
        COUNT(DISTINCT CASE WHEN af.customer_sk = bf.customer_sk THEN af.customer_sk END) AS shared_customers,
        ROUND(
            100.0 * COUNT(DISTINCT CASE WHEN af.customer_sk = bf.customer_sk THEN af.customer_sk END) /
            LEAST(COUNT(DISTINCT af.customer_sk), COUNT(DISTINCT bf.customer_sk)),
            2
        ) AS similarity_score
    FROM product_customer_matrix a
    CROSS JOIN product_customer_matrix b
    LEFT JOIN fact_transactions af ON a.product_id = af.product_id
    LEFT JOIN fact_transactions bf ON b.product_id = bf.product_id
    WHERE a.product_id < b.product_id
      AND a.category = b.category  -- Same category
    GROUP BY 1, 2, 3, 4
    HAVING COUNT(DISTINCT CASE WHEN af.customer_sk = bf.customer_sk THEN af.customer_sk END) >= 5
)
SELECT
    product_a_name,
    product_b_name,
    shared_customers,
    similarity_score
FROM product_similarity
WHERE similarity_score >= 20  -- At least 20% similarity
ORDER BY similarity_score DESC, shared_customers DESC
LIMIT 50;
