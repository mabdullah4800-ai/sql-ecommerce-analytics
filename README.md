<!-- DRAFT — review and rewrite in your own words before publishing -->

# E-commerce SQL Analytics

A small SQL analytics project that builds a synthetic e-commerce database in SQLite and answers ten realistic business questions about revenue, customers, refunds, and data quality.

## The problem it solves

Raw transactional data (customers, orders, line items, payments) is hard to act on directly. Stakeholders want answers: *Is revenue growing? Who are our best customers? Which products get refunded? Are there billing errors?* This project turns four messy tables into clear, decision-ready metrics using nothing but SQL.

The seed data is deliberately imperfect — missing countries, pending payments with no settle date, refunds as negative payment amounts, and orders whose payments do not match their line-item totals — so the queries also demonstrate basic data-quality checks.

## How to run it

Requires Python 3.13 (uses the bundled `sqlite3` module — no third-party packages).

```
python run_queries.py
```

This rebuilds `analytics.db` from `schema.sql` and `seed.sql`, then runs every query in `queries.sql` and prints each result as an aligned table.

## Files

| File | Purpose |
|------|---------|
| `schema.sql` | Table definitions (primary keys, foreign keys, types) |
| `seed.sql` | Synthetic data: ~50 customers, ~300 orders, ~700 items, ~280 payments |
| `queries.sql` | 10 analytical queries, each documented with its business question |
| `run_queries.py` | Builds the database and runs every query |

## Business questions and insights

1. **Monthly revenue trend with month-over-month growth %** — tracks net revenue per month and the percentage change versus the prior month.
2. **Top customers by lifetime value** — ranks the ten customers who have paid the most in total.
3. **Refund rate by product** — shows which products are most often tied to refunded orders.
4. **Payment mismatches** — flags orders where the payment total does not equal the order-items total (a billing/data-quality issue).
5. **Cohort / reorder analysis** — groups customers by signup month and measures what share became repeat buyers.
6. **Running cumulative revenue** — a running total of net revenue across all months.
7. **Revenue by country** — net revenue, customer count, and order count per country (NULL countries bucketed as "Unknown").
8. **Average order value by status** — AOV broken down across completed, pending, cancelled, and refunded orders.
9. **Top customer per country** — uses `ROW_NUMBER()` partitioned by country to surface the highest-value customer in each market.
10. **Best-selling products** — top five products by units sold, with an overall sales rank.

## Screenshot

<!-- TODO: add a screenshot of the run_queries.py output here -->

## What I learned

<!-- TODO: write one or two honest sentences about what you took away from this project -->
