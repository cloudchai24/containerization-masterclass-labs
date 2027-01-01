"""Book Desk: who has which book? A small web page and API that keep the loans of a library in PostgreSQL."""
import datetime
import os
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI, HTTPException
from fastapi.responses import HTMLResponse
from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool
from pydantic import BaseModel, Field

# The password comes from a file (a Compose secret), never from this code.
login = {"password": Path(os.environ["DB_PASSWORD_FILE"]).read_text().strip(), "row_factory": dict_row}
pool = ConnectionPool(os.environ["DATABASE_URL"], kwargs=login, min_size=1, max_size=5, open=False)
PAGE = (Path(__file__).parent / "page.html").read_text()

TABLE = """CREATE TABLE IF NOT EXISTS loans (
  id SERIAL PRIMARY KEY,
  book TEXT NOT NULL,
  reader TEXT NOT NULL,
  back_on DATE
)"""
# A table that is already there does not get the new column by itself.
COLUMN = "ALTER TABLE loans ADD COLUMN IF NOT EXISTS back_on DATE"


@asynccontextmanager
async def lifespan(app: FastAPI):
    pool.open(wait=True, timeout=30)
    with pool.connection() as conn:
        conn.execute(TABLE)
        conn.execute(COLUMN)
    yield
    pool.close()


app = FastAPI(title="Book Desk", lifespan=lifespan)


class Loan(BaseModel):
    book: str = Field(min_length=1, max_length=200)
    reader: str = Field(min_length=1, max_length=100)
    back_on: datetime.date | None = None


@app.get("/health")
def health():
    """Healthy means: I can read the loans. Not only: I am running."""
    try:
        list_loans()
    except Exception as e:
        print(f"not healthy: {str(e).splitlines()[0]}", flush=True)
        raise HTTPException(503, "I cannot read the loans")
    return {"status": "ok"}


@app.get("/", response_class=HTMLResponse)
def page():
    return PAGE


@app.get("/loans")
def list_loans():
    with pool.connection(timeout=3) as conn:
        return conn.execute("SELECT id, book, reader, back_on FROM loans ORDER BY id").fetchall()


@app.post("/loans", status_code=201)
def lend(loan: Loan):
    with pool.connection(timeout=3) as conn:
        return conn.execute("INSERT INTO loans (book, reader, back_on) VALUES (%s, %s, %s) RETURNING id, book, reader, back_on", (loan.book, loan.reader, loan.back_on)).fetchone()


@app.delete("/loans/{loan_id}")
def bring_back(loan_id: int):
    with pool.connection(timeout=3) as conn:
        if conn.execute("DELETE FROM loans WHERE id = %s", (loan_id,)).rowcount == 0:
            raise HTTPException(404, "no such loan")
    return {"back": loan_id}
