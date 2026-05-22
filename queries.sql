-- ============================================================
-- queries.sql -- Analytical queries against the e-commerce DB.
--
-- Each query is preceded by a comment header stating the business
-- question it answers. run_queries.py splits this file into separate
-- statements, so every query must end with a semicolon.
--
-- SQLite features used: CTEs, window functions (SUM OVER, RANK,
-- ROW_NUMBER, LAG), CASE expressions, multi-table JOINs, GROUP BY.
-- ============================================================


-- Q1: What is the monthly revenue trend, and how does each month
--     compare with the previous one (month-over-month growth %)?
--     Revenue = settled payments only (paid_date IS NOT NULL).
--     Refunds (negative amounts) are included so this is NET revenue.
--     Growth % is left NULL when the previous month is zero or
--     negative: a percentage change off a non-positive base is not a
--     meaningful number, so it is better to show nothing than nonsense.
WITH monthly AS (
    SELECT
        strftime('%Y-%m', paid_date) AS month,
        SUM(amount)                  AS net_revenue
    FROM payments
    WHERE paid_date IS NOT NULL
    GROUP BY strftime('%Y-%m', paid_date)
)
SELECT
    month,
    ROUND(net_revenue, 2)                                  AS net_revenue,
    ROUND(LAG(net_revenue) OVER (ORDER BY month), 2)        AS prev_month,
    CASE
        WHEN LAG(net_revenue) OVER (ORDER BY month) IS NULL  THEN NULL
        WHEN LAG(net_revenue) OVER (ORDER BY month) <= 0     THEN NULL
        ELSE ROUND(
            (net_revenue - LAG(net_revenue) OVER (ORDER BY month))
            * 100.0 / LAG(net_revenue) OVER (ORDER BY month), 1)
    END                                                    AS mom_growth_pct
FROM monthly
ORDER BY month;


-- Q2: Who are the top 10 customers by lifetime value (total net
--     amount they have actually paid us)? Customers with no settled
--     payment are excluded by the INNER JOIN.
SELECT
    c.id                       AS customer_id,
    c.country,
    COUNT(DISTINCT o.id)       AS orders_placed,
    ROUND(SUM(p.amount), 2)    AS lifetime_value
FROM customers   c
JOIN orders      o ON o.customer_id = c.id
JOIN payments    p ON p.order_id    = o.id
WHERE p.paid_date IS NOT NULL
GROUP BY c.id, c.country
ORDER BY lifetime_value DESC
LIMIT 10;


-- Q3: What is the refund rate per product? A product line item is
--     counted as "refunded" when its parent order has status='refunded'.
--     Refund rate = refunded line items / total line items.
SELECT
    oi.product,
    COUNT(*)                                                   AS times_ordered,
    SUM(CASE WHEN o.status = 'refunded' THEN 1 ELSE 0 END)      AS times_refunded,
    ROUND(
        SUM(CASE WHEN o.status = 'refunded' THEN 1 ELSE 0 END)
        * 100.0 / COUNT(*), 1)                                 AS refund_rate_pct
FROM order_items oi
JOIN orders      o ON o.id = oi.order_id
GROUP BY oi.product
ORDER BY refund_rate_pct DESC, times_ordered DESC;


-- Q4: Which orders have a payment total that does NOT match the
--     order_items total (data-quality / billing mismatch check)?
--     A small tolerance of 1 cent absorbs floating-point noise.
WITH order_value AS (
    SELECT order_id, SUM(qty * unit_price) AS items_total
    FROM order_items
    GROUP BY order_id
),
paid AS (
    SELECT order_id, SUM(amount) AS payments_total
    FROM payments
    GROUP BY order_id
)
SELECT
    o.id                                            AS order_id,
    o.status,
    ROUND(ov.items_total, 2)                        AS items_total,
    ROUND(COALESCE(p.payments_total, 0), 2)         AS payments_total,
    ROUND(COALESCE(p.payments_total, 0)
          - ov.items_total, 2)                      AS difference
FROM orders      o
JOIN order_value ov ON ov.order_id = o.id
LEFT JOIN paid   p  ON p.order_id  = o.id
WHERE ABS(COALESCE(p.payments_total, 0) - ov.items_total) > 0.01
ORDER BY ABS(COALESCE(p.payments_total, 0) - ov.items_total) DESC
LIMIT 20;


-- Q5: Cohort / reorder analysis -- grouping customers by the month
--     they signed up, what share of each cohort placed more than one
--     order (i.e. became repeat buyers)?
WITH customer_orders AS (
    SELECT
        c.id                              AS customer_id,
        strftime('%Y-%m', c.signup_date)  AS cohort_month,
        COUNT(o.id)                       AS order_count
    FROM customers c
    LEFT JOIN orders o ON o.customer_id = c.id
    GROUP BY c.id, strftime('%Y-%m', c.signup_date)
)
SELECT
    cohort_month,
    COUNT(*)                                                       AS customers,
    SUM(CASE WHEN order_count >= 2 THEN 1 ELSE 0 END)              AS repeat_buyers,
    ROUND(
        SUM(CASE WHEN order_count >= 2 THEN 1 ELSE 0 END)
        * 100.0 / COUNT(*), 1)                                     AS repeat_rate_pct
FROM customer_orders
GROUP BY cohort_month
ORDER BY cohort_month;


-- Q6: What is the cumulative (running) net revenue month by month?
--     Uses a windowed SUM ordered by month as a running total.
WITH monthly AS (
    SELECT
        strftime('%Y-%m', paid_date) AS month,
        SUM(amount)                  AS net_revenue
    FROM payments
    WHERE paid_date IS NOT NULL
    GROUP BY strftime('%Y-%m', paid_date)
)
SELECT
    month,
    ROUND(net_revenue, 2)                                          AS net_revenue,
    ROUND(SUM(net_revenue) OVER (ORDER BY month
          ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW), 2)    AS running_total
FROM monthly
ORDER BY month;


-- Q7: How much net revenue comes from each country, and how many
--     customers does each country have? Customers with a NULL country
--     are bucketed as 'Unknown' so they are not silently dropped.
SELECT
    COALESCE(c.country, 'Unknown')      AS country,
    COUNT(DISTINCT c.id)                AS customers,
    COUNT(DISTINCT o.id)                AS orders,
    ROUND(SUM(p.amount), 2)             AS net_revenue
FROM customers c
JOIN orders    o ON o.customer_id = c.id
JOIN payments  p ON p.order_id    = o.id
WHERE p.paid_date IS NOT NULL
GROUP BY COALESCE(c.country, 'Unknown')
ORDER BY net_revenue DESC;


-- Q8: What is the average order value (AOV) per order status?
--     AOV is based on the order_items total, not on payments, so it
--     reflects the catalogue value of what was ordered.
SELECT
    o.status,
    COUNT(DISTINCT o.id)                                  AS orders,
    ROUND(SUM(oi.qty * oi.unit_price), 2)                 AS gross_items_value,
    ROUND(SUM(oi.qty * oi.unit_price)
          / COUNT(DISTINCT o.id), 2)                      AS avg_order_value
FROM orders      o
JOIN order_items oi ON oi.order_id = o.id
GROUP BY o.status
ORDER BY avg_order_value DESC;


-- Q9: Within each country, rank customers by lifetime value and show
--     only the #1 customer per country. Demonstrates ROW_NUMBER()
--     partitioned by country.
WITH customer_ltv AS (
    SELECT
        c.id                          AS customer_id,
        COALESCE(c.country, 'Unknown') AS country,
        SUM(p.amount)                  AS lifetime_value
    FROM customers c
    JOIN orders    o ON o.customer_id = c.id
    JOIN payments  p ON p.order_id    = o.id
    WHERE p.paid_date IS NOT NULL
    GROUP BY c.id, COALESCE(c.country, 'Unknown')
),
ranked AS (
    SELECT
        country,
        customer_id,
        ROUND(lifetime_value, 2) AS lifetime_value,
        ROW_NUMBER() OVER (PARTITION BY country
                           ORDER BY lifetime_value DESC) AS rn
    FROM customer_ltv
)
SELECT country, customer_id, lifetime_value
FROM ranked
WHERE rn = 1
ORDER BY lifetime_value DESC;


-- Q10: What are the top 5 best-selling products by units sold, and
--      what is each product's overall sales rank? Uses RANK() so that
--      products with identical unit counts share a rank.
WITH product_units AS (
    SELECT
        product,
        SUM(qty)              AS units_sold,
        ROUND(SUM(qty * unit_price), 2) AS gross_revenue
    FROM order_items
    GROUP BY product
)
SELECT
    RANK() OVER (ORDER BY units_sold DESC) AS sales_rank,
    product,
    units_sold,
    gross_revenue
FROM product_units
ORDER BY sales_rank
LIMIT 5;
