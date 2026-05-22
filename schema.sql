-- ============================================================
-- schema.sql -- E-commerce analytics database schema (SQLite)
-- Re-runnable: drops existing tables before recreating them.
-- ============================================================

PRAGMA foreign_keys = ON;

-- Drop in reverse dependency order so FKs do not block the drop.
DROP TABLE IF EXISTS payments;
DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS customers;

-- ------------------------------------------------------------
-- customers: one row per registered shopper.
-- country may be NULL (some customers never completed their profile).
-- ------------------------------------------------------------
CREATE TABLE customers (
    id          INTEGER PRIMARY KEY,
    country     TEXT,                       -- ISO 3166-1 alpha-2 code, NULL allowed
    signup_date TEXT NOT NULL               -- ISO-8601 date 'YYYY-MM-DD'
);

-- ------------------------------------------------------------
-- orders: one row per placed order.
-- status is one of: completed, pending, cancelled, refunded.
-- ------------------------------------------------------------
CREATE TABLE orders (
    id          INTEGER PRIMARY KEY,
    customer_id INTEGER NOT NULL,
    order_date  TEXT NOT NULL,              -- ISO-8601 date
    status      TEXT NOT NULL,
    FOREIGN KEY (customer_id) REFERENCES customers (id)
);

-- ------------------------------------------------------------
-- order_items: line items belonging to an order.
-- unit_price is the price per single unit at time of purchase.
-- ------------------------------------------------------------
CREATE TABLE order_items (
    id         INTEGER PRIMARY KEY,
    order_id   INTEGER NOT NULL,
    product    TEXT NOT NULL,
    qty        INTEGER NOT NULL,
    unit_price REAL NOT NULL,
    FOREIGN KEY (order_id) REFERENCES orders (id)
);

-- ------------------------------------------------------------
-- payments: money movement against an order.
-- amount is negative for refunds.
-- paid_date is NULL while a payment is still pending.
-- ------------------------------------------------------------
CREATE TABLE payments (
    id        INTEGER PRIMARY KEY,
    order_id  INTEGER NOT NULL,
    amount    REAL NOT NULL,
    method    TEXT NOT NULL,                -- card, paypal, bank_transfer
    paid_date TEXT,                         -- NULL = not yet settled
    FOREIGN KEY (order_id) REFERENCES orders (id)
);
