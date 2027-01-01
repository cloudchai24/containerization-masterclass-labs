"""Extra for module 12: a throwaway PostgreSQL, started from Python with Testcontainers.
pip install "testcontainers[postgres]" "psycopg[binary]"
python test_containers.py      (in the root of chai-counter, with Docker running)
"""
from pathlib import Path

import psycopg
from testcontainers.community.postgres import PostgresContainer

with PostgresContainer("postgres:17-alpine", driver=None) as db:      # started, and ready
    with psycopg.connect(db.get_connection_url()) as conn:
        conn.execute(Path("db/init.sql").read_text())
        conn.execute("INSERT INTO orders (tea, cups, total) VALUES ('masala', 2, 60)")
        total = conn.execute("SELECT sum(total) FROM orders").fetchone()[0]
        assert total == 60, total
print("ok   one order is saved, total", total)                        # the container is gone again
