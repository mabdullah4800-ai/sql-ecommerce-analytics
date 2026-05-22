# SQL E-commerce Analytics

A small SQLite database for a made-up online store, with a set of SQL queries
that answer the kind of business questions an analyst actually gets asked.

I built this to practise writing analytical SQL against data that isn't tidy.
The seed data has null values, refunds, and a few records that don't quite tie
up, because real data is never clean and I wanted the queries to deal with that
rather than assume it away.

![Query output](docs/sample-output.png)

## What's in here

- `schema.sql` - four tables: customers, orders, order_items and payments, with
  primary and foreign keys
- `seed.sql` - synthetic data, roughly 50 customers and 300 orders, with some
  deliberate mess: missing countries, pending payments with no paid date,
  refunds, an order with no payment, a cancelled order
- `queries.sql` - 10 queries, each with a comment above it saying which
  business question it answers
- `run_queries.py` - builds the database and prints the result of every query

## The questions it answers

1. Monthly revenue trend, and month-over-month growth
2. Top 10 customers by lifetime value
3. Refund rate for each product
4. Orders where the payment total doesn't match the order items total
5. Cohort analysis - by signup month, how many customers became repeat buyers
6. Running cumulative revenue, month by month
7. Revenue and customer count by country
8. Average order value by order status
9. The top customer in each country
10. Best-selling products by units sold, with their overall rank

Between them the queries use JOINs, GROUP BY, CTEs, window functions (LAG,
running SUM, ROW_NUMBER and RANK) and CASE expressions.

## Running it

You only need Python, since SQLite comes built in. From the project folder:

```bash
python run_queries.py
```

It rebuilds `analytics.db` from `schema.sql` and `seed.sql` each time, then runs
every query in `queries.sql` and prints the results. You can also open the
queries in any SQLite tool if you'd rather poke around yourself.

## What I learned

The thing that caught me out was month-over-month growth. One month had negative
net revenue because refunds outweighed sales, and a percentage change measured
against a negative number is meaningless - it gave me a -2400% figure. I changed
the query to return NULL for those rows instead. It's a small fix, but it's the
kind of edge case that decides whether a number can be trusted or not.

I also got a lot more comfortable with when a window function is the right tool.
A running total or a per-country rank needs every row kept, so GROUP BY can't do
it - that finally clicked properly while building queries 6 and 9.

## A note on the data

All the data is synthetic, generated for this project. Nothing here is real.
