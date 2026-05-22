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


def heading_and_code(block):
    """Split one query block into (heading, sql_code).

    `block` is a chunk of the file containing a query and the comment
    lines above it. The heading is the last unbroken run of '--' comment
    lines sitting directly on top of the SQL (a blank line breaks the
    run, so the file's top banner is not picked up as Q1's heading).
    """
    comment_run = []
    code_lines = []
    for line in block.splitlines():
        stripped = line.strip()
        if code_lines:
            if stripped:
                code_lines.append(line)
        elif not stripped:
            comment_run = []  # blank line: start the comment run over
        elif stripped.startswith("--"):
            comment_run.append(stripped.lstrip("-").strip())
        else:
            code_lines.append(line)  # first line of actual SQL
    heading = " ".join(comment_run).strip() or "(query)"
    return heading, "\n".join(code_lines).strip()


def split_statements(sql_text):
    """Split a .sql file into (heading, statement) pairs.

    Statements are separated by ';'. We cannot just str.split(';'),
    because a ';' can appear inside a string literal or a comment.
    sqlite3.complete_statement() knows the SQLite grammar, so we feed it
    lines until it confirms a complete statement -- that is the safe
    way to find a real terminator.
    """
    pairs = []
    buffer = ""
    for line in sql_text.splitlines(keepends=True):
        buffer += line
        if sqlite3.complete_statement(buffer):
            heading, code = heading_and_code(buffer)
            if code:
                pairs.append((heading, code))
            buffer = ""
    # Anything left over is a final statement with no trailing ';'.
    if buffer.strip():
        heading, code = heading_and_code(buffer)
        if code:
            pairs.append((heading, code))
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
