"""
run_queries.py -- Build the e-commerce analytics database and run every
analytical query in queries.sql, printing each result as an aligned table.

Standard library only (sqlite3). Run from the project folder:

    python run_queries.py

Steps performed:
  1. (Re)create analytics.db from schema.sql.
  2. Load the synthetic data from seed.sql.
  3. Split queries.sql into individual statements.
  4. Execute each query and print the result as a readable table, using
     the leading SQL comment block as the heading.
"""

import os
import sqlite3
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
DB_PATH = os.path.join(HERE, "analytics.db")
SCHEMA_FILE = os.path.join(HERE, "schema.sql")
SEED_FILE = os.path.join(HERE, "seed.sql")
QUERIES_FILE = os.path.join(HERE, "queries.sql")


def read_file(path):
    """Return the full text of a file, or exit with a clear error."""
    if not os.path.exists(path):
        sys.exit("ERROR: required file not found: {}".format(path))
    with open(path, "r", encoding="utf-8") as handle:
        return handle.read()


def build_database():
    """Create a fresh analytics.db from schema.sql and seed.sql."""
    # Start clean every run so the project is fully reproducible.
    if os.path.exists(DB_PATH):
        os.remove(DB_PATH)

    conn = sqlite3.connect(DB_PATH)
    conn.execute("PRAGMA foreign_keys = ON;")
    # executescript runs multiple statements at once -- ideal for DDL/seed.
    conn.executescript(read_file(SCHEMA_FILE))
    conn.executescript(read_file(SEED_FILE))
    conn.commit()
    return conn


def split_statements(sql_text):
    """
    Split a .sql file into (heading, statement) pairs.

    A statement ends at a ';'. The "heading" is the block of leading
    '--' comment lines immediately above the statement; it is used as a
    human-readable title when printing results. Empty statements (e.g.
    trailing whitespace or comment-only chunks) are skipped.
    """
    pairs = []
    for chunk in sql_text.split(";"):
        comment_lines = []
        code_lines = []
        for line in chunk.splitlines():
            stripped = line.strip()
            if not stripped:
                continue
            if stripped.startswith("--"):
                # Only treat as a heading line if no SQL has appeared yet.
                if not code_lines:
                    comment_lines.append(stripped.lstrip("-").strip())
            else:
                code_lines.append(line)
        statement = "\n".join(code_lines).strip()
        if not statement:
            continue  # skip empty / comment-only chunks
        heading = " ".join(comment_lines).strip() or "(query)"
        pairs.append((heading, statement))
    return pairs


def print_table(columns, rows):
    """Print rows as a left-aligned, fixed-width text table."""
    if not rows:
        print("  (no rows returned)")
        return

    # Convert every cell to a display string (None -> 'NULL').
    str_rows = [
        ["NULL" if value is None else str(value) for value in row]
        for row in rows
    ]
    # Column width = widest of header and all cell values in that column.
    widths = [len(col) for col in columns]
    for row in str_rows:
        for i, cell in enumerate(row):
            widths[i] = max(widths[i], len(cell))

    def format_row(values):
        return "  ".join(
            value.ljust(widths[i]) for i, value in enumerate(values)
        )

    print("  " + format_row(list(columns)))
    print("  " + "  ".join("-" * w for w in widths))
    for row in str_rows:
        print("  " + format_row(row))


def main():
    conn = build_database()
    cursor = conn.cursor()

    queries = split_statements(read_file(QUERIES_FILE))
    print("Loaded {} queries from queries.sql\n".format(len(queries)))

    for index, (heading, statement) in enumerate(queries, start=1):
        print("=" * 70)
        print("[{}] {}".format(index, heading))
        print("=" * 70)
        try:
            cursor.execute(statement)
            columns = [d[0] for d in cursor.description] if cursor.description else []
            rows = cursor.fetchall()
            print_table(columns, rows)
        except sqlite3.Error as exc:
            # Report and continue so one bad query does not stop the run.
            print("  SQL ERROR: {}".format(exc))
        print()

    conn.close()
    print("Done. Database written to {}".format(DB_PATH))


if __name__ == "__main__":
    main()
