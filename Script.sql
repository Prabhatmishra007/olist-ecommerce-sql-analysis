-- Q1: Total revenue and order count per product category
 SELECT p.product_category_name, COUNT(oi.order_id) AS total_orders,
ROUND(SUM(oi.price), 2) AS total_revenue FROM order_items oi
JOIN products p ON oi.product_id = p.product_id
GROUP BY p.product_category_name
ORDER BY total_revenue DESC 
LIMIT 10;

-- Q2: Order volume per customer state
 SELECT c.customer_state, COUNT(o.order_id) AS total_orders
 FROM orders o 
 JOIN customers c 
 ON o.customer_id = c.customer_id
 GROUP BY c.customer_state
 ORDER BY total_orders DESC;

-- Q3: Average review score by category — quality signal 
SELECT p.product_category_name, ROUND(AVG(r.review_score), 2) AS avg_review,
COUNT(r.review_score) AS review_count FROM order_items oi
JOIN products p 
ON oi.product_id = p.product_id 
JOIN order_reviews r 
ON oi.order_id = r.order_id 
GROUP BY p.product_category_name 
ORDER BY avg_review DESC;

-- Q4: Average freight cost per order status
SELECT o.order_status, ROUND(AVG(oi.freight_value), 2) AS avg_freight,
COUNT(o.order_id) AS order_count FROM orders o
JOIN order_items oi
ON o.order_id = oi.order_id
GROUP BY o.order_status
ORDER BY avg_freight DESC;

-- Q5: Top 10 cities by GMV — your headline e-com metric
SELECT c.customer_city, c.customer_state, COUNT(DISTINCT o.order_id) AS total_orders,
ROUND(SUM(oi.price), 2) AS gmv FROM orders o 
JOIN customers c 
ON o.customer_id = c.customer_id
JOIN order_items oi
ON o.order_id = oi.order_id
GROUP BY c.customer_city, c.customer_state
ORDER BY gmv desc
LIMIT 10;

-- Q6: Freight as % of revenue — spots expensive-to-ship categories
SELECT 
    p.product_category_name, 
    ROUND(SUM(oi.price), 2) AS total_revenue,
    ROUND(SUM(oi.freight_value), 2) AS total_freight,
    ROUND(SUM(oi.freight_value) * 100.0 / SUM(oi.price), 2) AS freight_pct
FROM order_items oi
JOIN products p 
    ON oi.product_id = p.product_id
GROUP BY p.product_category_name
HAVING SUM(oi.freight_value) * 100.0 / SUM(oi.price) > 30
ORDER BY freight_pct DESC;

-- Q7: Repeat customers — foundation of your retention analysis
SELECT customer_id, COUNT(order_id) AS total_orders, 
ROUND(SUM(0), 2) FROM orders
GROUP BY customer_id 
HAVING COUNT(order_id) > 1
ORDER BY total_orders DESC;

-- Q8: Volume ≠ quality — find at-risk high-volume categories
SELECT p.product_category_name, COUNT(oi.order_id) AS total_orders,
ROUND(AVG(r.review_score), 2) AS avg_review, ROUND(SUM(oi.price), 2) AS total_revenue 
FROM order_items oi JOIN products p
ON oi.product_id = p.product_id 
JOIN order_reviews r 
ON oi.order_id = r.order_id
GROUP BY p.product_category_name
HAVING COUNT(oi.order_id) > 100 AND AVG(r.review_score) < 3.5
ORDER BY total_revenue DESC;

--Query 9 — Seller performance— top 10 sellers by total revenue with their average review score
SELECT
  oi.seller_id,
  COUNT(DISTINCT oi.order_id)             AS total_orders,
  ROUND(SUM(oi.price)::NUMERIC, 2)        AS total_revenue,
  ROUND(AVG(r.review_score)::NUMERIC, 2)  AS avg_review_score,
  DENSE_RANK() OVER (
    ORDER BY SUM(oi.price) DESC
  )                                        AS revenue_rank
FROM order_items oi
JOIN order_reviews r ON oi.order_id = r.order_id
GROUP BY oi.seller_id
ORDER BY total_revenue DESC
LIMIT 10;
-- Q10: Monthly GMV trend — time series for your Power BI line chart
 SELECT strftime('%Y-%m', o.order_purchase_timestamp) AS month,
COUNT(DISTINCT o.order_id) AS total_orders,
ROUND(SUM(oi.price), 2) AS monthly_gmv FROM orders o
JOIN order_items oi
ON o.order_id = oi.order_id
GROUP BY month ORDER BY month ASC;


-- =============================================================
-- OLIST E-COMMERCE DATASET | SQL PRACTICE
-- Topics: Window Functions, Aggregations, CTEs, Ranking
-- Dataset: Olist Brazilian E-Commerce (PostgreSQL)
-- =============================================================


-- =============================================================
-- SECTION 1: RANKING & CATEGORY ANALYSIS
-- =============================================================

-- Top 3 product categories by total revenue (GMV)
-- Uses DENSE_RANK to handle ties; wraps subquery to filter by rank
SELECT *
FROM (
    select
        p.product_category_name                             AS category,
        COUNT(DISTINCT oi.order_id)                         AS total_orders,
        ROUND(SUM(oi.price), 2)                             AS gmv,
        DENSE_RANK() OVER (ORDER BY SUM(oi.price) DESC)     AS revenue_rank
    FROM order_items oi
    JOIN products p ON oi.product_id = p.product_id
    GROUP BY p.product_category_name
) ranked
WHERE revenue_rank <= 3;


-- Top seller (by revenue) within each product category
-- RANK() partitioned by category; ties get the same rank, next rank skips
SELECT *
FROM (
    SELECT
        p.product_category_name                                                          AS category,
        oi.seller_id,
        ROUND(SUM(oi.price), 2)                                                          AS seller_revenue,
        RANK() OVER (PARTITION BY p.product_category_name ORDER BY SUM(oi.price) DESC)  AS seller_rank
    FROM order_items oi
    JOIN products p ON oi.product_id = p.product_id
    GROUP BY p.product_category_name, oi.seller_id
) ranked
WHERE seller_rank = 1
ORDER BY seller_revenue DESC;


-- First order placed by each customer (earliest order by timestamp)
-- ROW_NUMBER() partitioned by customer; rn = 1 gives the first order
SELECT customer_id, order_id, order_purchase_timestamp AS first_order_date
FROM (
    SELECT
        customer_id,
        order_id,
        order_purchase_timestamp,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY order_purchase_timestamp ASC
        ) AS rn
    FROM orders
) t
WHERE rn = 1
ORDER BY first_order_date;


-- =============================================================
-- SECTION 2: TIME SERIES — RUNNING TOTAL & ROLLING AVERAGE
-- =============================================================

-- Monthly GMV with cumulative total and 3-month rolling average
-- Useful for spotting growth trends and seasonality on Olist
SELECT
    month,
    monthly_gmv,
    SUM(monthly_gmv) OVER (
        ORDER BY month
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    )                                                           AS cumulative_gmv,
    AVG(monthly_gmv) OVER (
        ORDER BY month
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    )                                                           AS rolling_3m_avg_gmv
FROM (
    SELECT
        TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM')          AS month,
        ROUND(SUM(oi.price)::NUMERIC, 2)                        AS monthly_gmv
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    GROUP BY month
) monthly
ORDER BY month;


-- =============================================================
-- SECTION 3: GMV SHARE (PARETO / % CONTRIBUTION)
-- =============================================================

-- Each category's revenue as % of total platform GMV
-- SUM() OVER () without partition gives the grand total across all rows
SELECT
    category,
    cat_revenue,
    total_gmv,
    ROUND(cat_revenue * 100.0 / total_gmv, 2)   AS pct_of_total_gmv
FROM (
    SELECT
        p.product_category_name                                     AS category,
        ROUND(SUM(oi.price), 2)                                     AS cat_revenue,
        SUM(SUM(oi.price)) OVER ()                                  AS total_gmv   -- grand total using nested window
    FROM order_items oi
    JOIN products p ON oi.product_id = p.product_id
    GROUP BY p.product_category_name
) cat_summary
ORDER BY pct_of_total_gmv DESC;


-- =============================================================
-- SECTION 4: MONTH-OVER-MONTH (MoM) GROWTH
-- =============================================================

-- Monthly GMV with MoM absolute change and growth percentage
-- LAG() fetches previous month's GMV; NULLIF avoids division by zero
SELECT
    month,
    monthly_gmv,
    prev_gmv,
    monthly_gmv - prev_gmv                                          AS mom_change,
    ROUND(
        (monthly_gmv - prev_gmv) * 100.0 / NULLIF(prev_gmv, 0),
    2)                                                              AS mom_growth_pct
FROM (
    SELECT
        TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM')              AS month,
        ROUND(SUM(oi.price)::NUMERIC, 2)                            AS monthly_gmv,
        LAG(ROUND(SUM(oi.price)::NUMERIC, 2)) OVER (
            ORDER BY TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM')
        )                                                           AS prev_gmv
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    GROUP BY TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM')
) monthly
ORDER BY month;


-- =============================================================
-- SECTION 5: REPEAT PURCHASE ANALYSIS
-- =============================================================

-- Average days between orders for repeat customers
-- LAG() gives the previous order timestamp; EXTRACT(EPOCH) converts interval to seconds → days
SELECT
    customer_id,
    COUNT(order_id)                                             AS total_orders,
    ROUND(AVG(days_since_prev)::NUMERIC, 1)                    AS avg_days_between_orders
FROM (
    SELECT
        customer_id,
        order_id,
        order_purchase_timestamp,
        LAG(order_purchase_timestamp) OVER (
            PARTITION BY customer_id
            ORDER BY order_purchase_timestamp
        )                                                       AS prev_order_ts,
        EXTRACT(EPOCH FROM (
            order_purchase_timestamp -
            LAG(order_purchase_timestamp) OVER (
                PARTITION BY customer_id
                ORDER BY order_purchase_timestamp
            )
        )) / 86400.0                                            AS days_since_prev   -- convert seconds to days
    FROM orders
) order_gaps
WHERE days_since_prev IS NOT NULL     -- exclude first orders (no previous to compare)
GROUP BY customer_id
HAVING COUNT(order_id) > 1           -- only customers with more than 1 order
ORDER BY avg_days_between_orders;


-- =============================================================
-- SECTION 6: BASIC WINDOW FUNCTION PRACTICE
-- =============================================================

-- Total platform GMV as a constant column on every row (no partition)
SELECT *, SUM(price) OVER () AS total_gmv
FROM order_items;

-- Total revenue per product across all orders it appears in
SELECT *, SUM(price) OVER (PARTITION BY product_id) AS total_rev
FROM order_items;

-- Average price per product (useful to spot outlier-priced listings)
SELECT *, ROUND(AVG(price) OVER (PARTITION BY product_id), 2) AS avg_price
FROM order_items;

-- Number of items in each order (order-level item count)
SELECT *, COUNT(*) OVER (PARTITION BY order_id) AS total_order
FROM order_items;

-- Minimum price in each product category (baseline price per category)
SELECT *, MIN(price) OVER (PARTITION BY product_category_name) AS min_price
FROM order_items oi
JOIN products p ON p.product_id = oi.product_id;

-- Maximum price across the entire platform (global benchmark)
SELECT *, MAX(price) OVER () AS max_price
FROM order_items;

-- Running total of revenue ordered by purchase timestamp (time-ordered accumulation)
SELECT *,
    SUM(price) OVER (
        ORDER BY order_purchase_timestamp
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS run_total
FROM orders o
JOIN order_items oi ON o.order_id = oi.order_id;

-- Monthly GMV summary (base aggregation — used as input for window function CTEs below)
SELECT
    TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM')  AS month,
    SUM(oi.price)                                   AS monthly_gmv
FROM orders o
JOIN order_items oi ON o.order_id = oi.order_id
GROUP BY month
ORDER BY month;


-- =============================================================
-- SECTION 7: CTE-BASED WINDOW FUNCTIONS (CLEANER STYLE)
-- =============================================================

-- Running total of monthly GMV using CTE for readability
WITH monthly AS (
    SELECT
        TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM')  AS month,
        SUM(oi.price)                                   AS monthly_gmv
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    GROUP BY month
)
SELECT
    month,
    monthly_gmv,
    SUM(monthly_gmv) OVER (ORDER BY month) AS running_total
FROM monthly;


-- 3-month rolling average GMV (smooths short-term spikes for trend analysis)
WITH monthly AS (
    SELECT
        TO_CHAR(order_purchase_timestamp, 'YYYYMM')     AS month,
        SUM(price)                                      AS monthly_gmv
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    GROUP BY month
)
SELECT
    month,
    monthly_gmv,
    ROUND(
        AVG(monthly_gmv) OVER (
            ORDER BY month
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
        ), 2
    ) AS roll_avg
FROM monthly;


-- Each item's price as % of its order total
-- Useful for identifying which item drives most of an order's value
SELECT *,
    ROUND(100 * price / SUM(price) OVER (PARTITION BY order_id), 2) AS pct
FROM order_items;


-- Comprehensive monthly GMV dashboard in one query:
-- running total | 3-month rolling avg | MoM change
WITH monthly AS (
    SELECT
        TO_CHAR(order_purchase_timestamp, 'YYYY-MM')    AS month,
        SUM(price)                                      AS monthly_gmv
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    GROUP BY month
)
SELECT
    month,
    monthly_gmv,
    SUM(monthly_gmv) OVER (ORDER BY month)             AS run_total_gmv,
    AVG(monthly_gmv) OVER (
        ORDER BY month
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    )                                                  AS roll_3_mon_avg,
    LAG(monthly_gmv) OVER (ORDER BY month)             AS pre_month_gmv,
    monthly_gmv - LAG(monthly_gmv) OVER (ORDER BY month) AS m_to_m_change
FROM monthly;
=============================================================
-- OLIST E-COMMERCE | WINDOW FUNCTIONS PRACTICE — WF-Q1 to WF-Q9
-- Dataset: Olist Brazilian E-Commerce (PostgreSQL)
-- =============================================================
 
 
-- ------------------------------------------------------------
-- WF-Q1 | Top 3 categories by GMV (DENSE_RANK)
-- DENSE_RANK: no gaps in rank when ties exist (e.g. 1,2,2,3)
-- ------------------------------------------------------------
SELECT *
FROM (
    SELECT
        p.product_category_name                                     AS category,
        COUNT(DISTINCT oi.order_id)                                 AS total_orders,
        ROUND(SUM(oi.price), 2)                                     AS gmv,
        DENSE_RANK() OVER (ORDER BY SUM(oi.price) DESC)             AS revenue_rank
    FROM order_items oi
    JOIN products p ON oi.product_id = p.product_id
    GROUP BY p.product_category_name
) ranked
WHERE revenue_rank <= 3;
 
 
-- ------------------------------------------------------------
-- WF-Q2 | Top seller per category by revenue (RANK + PARTITION BY)
-- RANK: ties get same rank; next rank skips (e.g. 1,2,2,4)
-- PARTITION BY category so ranking resets for each category
-- ------------------------------------------------------------
SELECT *
FROM (
    SELECT
        p.product_category_name                                                         AS category,
        oi.seller_id,
        ROUND(SUM(oi.price), 2)                                                         AS seller_revenue,
        RANK() OVER (PARTITION BY p.product_category_name ORDER BY SUM(oi.price) DESC) AS seller_rank
    FROM order_items oi
    JOIN products p ON oi.product_id = p.product_id
    GROUP BY p.product_category_name, oi.seller_id
) ranked
WHERE seller_rank = 1
ORDER BY seller_revenue DESC;
 
 
-- ------------------------------------------------------------
-- WF-Q3 | First order per customer (ROW_NUMBER deduplication)
-- ROW_NUMBER: always unique — no ties, even with same timestamp
-- rn = 1 gives exactly the earliest order per customer
-- ------------------------------------------------------------
SELECT customer_id, order_id, order_purchase_timestamp AS first_order_date
FROM (
    SELECT
        customer_id,
        order_id,
        order_purchase_timestamp,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY order_purchase_timestamp ASC
        ) AS rn
    FROM orders
) t
WHERE rn = 1
ORDER BY first_order_date;
 
 
-- ------------------------------------------------------------
-- WF-Q4 | Cumulative monthly GMV + 3-month rolling average
-- ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW → running total
-- ROWS BETWEEN 2 PRECEDING AND CURRENT ROW → 3-month rolling window
-- ------------------------------------------------------------
SELECT
    month,
    monthly_gmv,
    SUM(monthly_gmv) OVER (
        ORDER BY month
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    )                                                           AS cumulative_gmv,
    ROUND(AVG(monthly_gmv) OVER (
        ORDER BY month
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    ), 2)                                                       AS rolling_3m_avg_gmv
FROM (
    SELECT
        TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM')          AS month,
        ROUND(SUM(oi.price)::NUMERIC, 2)                        AS monthly_gmv
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    GROUP BY month
) monthly
ORDER BY month;
 
 
-- ------------------------------------------------------------
-- WF-Q5 | Each category's % share of total platform GMV
-- SUM() OVER () with no partition = grand total across all rows
-- Divide each category revenue by grand total for Pareto analysis
-- ------------------------------------------------------------
SELECT
    category,
    cat_revenue,
    total_gmv,
    ROUND(cat_revenue * 100.0 / total_gmv, 2)                   AS pct_of_total_gmv
FROM (
    SELECT
        p.product_category_name                                  AS category,
        ROUND(SUM(oi.price), 2)                                  AS cat_revenue,
        SUM(SUM(oi.price)) OVER ()                               AS total_gmv    -- nested agg: SUM of GROUP BY sums
    FROM order_items oi
    JOIN products p ON oi.product_id = p.product_id
    GROUP BY p.product_category_name
) cat_summary
ORDER BY pct_of_total_gmv DESC;
 
 
-- ------------------------------------------------------------
-- WF-Q6 | Month-over-Month GMV change + growth % (LAG)
-- LAG() fetches previous row's value (previous month's GMV here)
-- NULLIF(prev_gmv, 0) prevents division-by-zero on first month
-- ------------------------------------------------------------
SELECT
    month,
    monthly_gmv,
    prev_gmv,
    monthly_gmv - prev_gmv                                       AS mom_change,
    ROUND(
        (monthly_gmv - prev_gmv) * 100.0 / NULLIF(prev_gmv, 0),
    2)                                                           AS mom_growth_pct
FROM (
    SELECT
        TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM')           AS month,
        ROUND(SUM(oi.price)::NUMERIC, 2)                         AS monthly_gmv,
        LAG(ROUND(SUM(oi.price)::NUMERIC, 2)) OVER (
            ORDER BY TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM')
        )                                                        AS prev_gmv
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    GROUP BY TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM')
) monthly
ORDER BY month;
 
 
-- ------------------------------------------------------------
-- WF-Q7 | Average days between orders per customer (LAG on dates)
-- LAG on timestamp gives previous order date per customer
-- EXTRACT(EPOCH FROM interval) converts to seconds → divide by 86400 for days
-- WHERE filters out first orders (no LAG value = NULL)
-- HAVING keeps only repeat customers (more than 1 order)
-- ------------------------------------------------------------
SELECT
    customer_id,
    COUNT(order_id)                                              AS total_orders,
    ROUND(AVG(days_since_prev)::NUMERIC, 1)                     AS avg_days_between_orders
FROM (
    SELECT
        customer_id,
        order_id,
        order_purchase_timestamp,
        LAG(order_purchase_timestamp) OVER (
            PARTITION BY customer_id
            ORDER BY order_purchase_timestamp
        )                                                        AS prev_order_ts,
        EXTRACT(EPOCH FROM (
            order_purchase_timestamp -
            LAG(order_purchase_timestamp) OVER (
                PARTITION BY customer_id
                ORDER BY order_purchase_timestamp
            )
        )) / 86400.0                                             AS days_since_prev
    FROM orders
) order_gaps
WHERE days_since_prev IS NOT NULL       -- exclude first-ever order per customer
GROUP BY customer_id
HAVING COUNT(order_id) > 1             -- only customers who ordered more than once
ORDER BY avg_days_between_orders;
 
 
-- ------------------------------------------------------------
-- WF-Q8 | 7-day rolling average of daily order count
-- COUNT orders per day first, then apply 7-day rolling window
-- ROWS BETWEEN 6 PRECEDING AND CURRENT ROW = today + last 6 days = 7 days
-- Useful for spotting demand spikes / dips on the platform
-- ------------------------------------------------------------
WITH daily_orders AS (
    SELECT
        DATE(order_purchase_timestamp)          AS order_date,
        COUNT(DISTINCT order_id)                AS daily_order_count
    FROM orders
    GROUP BY order_date
)
SELECT
    order_date,
    daily_order_count,
    ROUND(AVG(daily_order_count) OVER (
        ORDER BY order_date
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ), 1)                                       AS rolling_7d_avg_orders
FROM daily_orders
ORDER BY order_date;
 
 
-- ------------------------------------------------------------
-- WF-Q9 | Product price vs category average & max benchmark
-- AVG() and MAX() partitioned by category = per-category benchmarks
-- price - avg_price shows how far each product deviates from category norm
-- Useful for pricing strategy: identify overpriced or underpriced SKUs
-- ------------------------------------------------------------
SELECT
    oi.product_id,
    p.product_category_name                                      AS category,
    ROUND(oi.price, 2)                                           AS price,
    ROUND(AVG(oi.price) OVER (
        PARTITION BY p.product_category_name
    ), 2)                                                        AS category_avg_price,
    ROUND(MAX(oi.price) OVER (
        PARTITION BY p.product_category_name
    ), 2)                                                        AS category_max_price,
    ROUND(oi.price - AVG(oi.price) OVER (
        PARTITION BY p.product_category_name
    ), 2)                                                        AS deviation_from_avg    -- positive = priced above avg
FROM order_items oi
JOIN products p ON oi.product_id = p.product_id
ORDER BY category, deviation_from_avg DESC;
--ADV-Q1: Pareto — cumulative % GMV to find top categories = 80% of revenue

WITH cat_revenue AS ( SELECT p.product_category_name AS category, ROUND(SUM(oi.price)::NUMERIC, 2)
AS revenue FROM order_items oi JOIN products p ON 
oi.product_id = p.product_id GROUP BY p.product_category_name ), 
ranked AS ( SELECT category, revenue, ROUND(revenue * 100.0 / SUM(revenue) OVER () ::NUMERIC, 2) 
AS pct_of_total, ROUND(SUM(revenue) OVER ( ORDER BY revenue DESC ROWS UNBOUNDED PRECEDING ) * 100.0 / SUM(revenue) 
OVER () ::NUMERIC, 2) AS cumulative_pct FROM cat_revenue ) 
SELECT category, revenue, pct_of_total, cumulative_pct FROM ranked ORDER BY revenue DESC;


-- ADV-Q2: New vs returning customers per month
 WITH first_orders AS ( SELECT customer_id, MIN(order_purchase_timestamp) AS first_order_ts 
FROM orders GROUP BY customer_id ), orders_flagged AS ( SELECT TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM') AS month,
o.customer_id,
CASE WHEN TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM') = TO_CHAR(f.first_order_ts, 'YYYY-MM') THEN 'new' 
ELSE 'returning' END AS customer_type FROM orders o 
JOIN first_orders f ON o.customer_id = f.customer_id )
SELECT month, COUNT(*) FILTER (WHERE customer_type = 'new') AS new_customers,
COUNT(*) FILTER (WHERE customer_type = 'returning') AS returning_customers, 
COUNT(*) AS total_customers FROM orders_flagged GROUP BY month ORDER BY month;


-- ADV-Q3: Seller scorecard — rank sellers by revenue with review quality
 WITH seller_stats AS ( SELECT oi.seller_id, COUNT(DISTINCT oi.order_id) AS total_orders,
 ROUND(SUM(oi.price)::NUMERIC, 2) AS total_revenue, ROUND(AVG(r.review_score)::NUMERIC, 2) AS avg_review FROM order_items oi
 JOIN order_reviews r ON oi.order_id = r.order_id GROUP BY oi.seller_id )
 SELECT seller_id, total_orders, total_revenue, avg_review,
 DENSE_RANK() OVER (ORDER BY total_revenue DESC) AS revenue_rank,
 DENSE_RANK() OVER (ORDER BY avg_review DESC) AS review_rank FROM seller_stats
 WHERE total_orders >= 10
 
 -- ADV-Q4: Cohort GMV — how much does each acquisition cohort spend over time?
  WITH cohort_base AS ( SELECT customer_id, TO_CHAR(MIN(order_purchase_timestamp), 'YYYY-MM') AS cohort_month
 FROM orders GROUP BY customer_id ), orders_with_cohort AS ( SELECT c.cohort_month, 
 TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM') AS order_month,
 SUM(oi.price) AS revenue FROM orders o
 JOIN cohort_base c ON o.customer_id = c.customer_id
 JOIN order_items oi ON o.order_id = oi.order_id
 GROUP BY c.cohort_month, order_month )
 SELECT cohort_month, order_month, 
 ROUND(revenue::NUMERIC, 2) AS cohort_revenue, 
 ROUND(SUM(revenue) OVER ( PARTITION BY cohort_month 
 ORDER BY order_month ROWS UNBOUNDED PRECEDING )::NUMERIC, 2) AS cumulative_cohort_revenue FROM orders_with_cohort
 ORDER BY cohort_month, order_month;
 
 
 -- ADV-Q5: Freight cost % of revenue per category — with MoM trend
 WITH monthly_cat AS ( SELECT TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM') AS month,
 p.product_category_name AS category, ROUND(SUM(oi.price)::NUMERIC, 2) AS revenue, 
 ROUND(SUM(oi.freight_value)::NUMERIC, 2) AS freight FROM orders o 
 JOIN order_items oi ON o.order_id = oi.order_id 
 JOIN products p ON oi.product_id = p.product_id 
 GROUP BY month, category ), with_ratios AS ( SELECT month, category, revenue, freight, 
 ROUND(freight * 100.0 / NULLIF(revenue, 0)::NUMERIC, 2) AS freight_pct,
 LAG(ROUND(freight * 100.0 / NULLIF(revenue, 0)::NUMERIC, 2)) OVER (PARTITION BY category ORDER BY month) AS prev_freight_pct
 FROM monthly_cat ) 
 SELECT month, category, revenue, freight, freight_pct, freight_pct - prev_freight_pct AS freight_pct_change FROM with_ratios
 WHERE freight_pct > 25
 ORDER BY freight_pct DESC;