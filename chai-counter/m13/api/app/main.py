"""Chai Counter API: take tea orders, store them in PostgreSQL, count today's cups in Redis."""
import os
from contextlib import asynccontextmanager

import redis
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field
from psycopg_pool import ConnectionPool

MENU = {"masala": 30, "ginger": 25, "cardamom": 35, "plain": 20}  # price in rupees

DB_URL = os.getenv("DATABASE_URL", "postgresql://chai:chai@db:5432/chai")
REDIS_URL = os.getenv("REDIS_URL", "redis://cache:6379/0")

# The password can come from a file (a Compose secret) instead of the address above.
secret = os.getenv("DB_PASSWORD_FILE")
login = {"password": open(secret).read().strip()} if secret else {}

pool = ConnectionPool(DB_URL, kwargs=login, min_size=1, max_size=5, open=False)
# One second is enough for a counter. The customer does not wait longer for it.
cache = redis.Redis.from_url(REDIS_URL, decode_responses=True, socket_connect_timeout=1, socket_timeout=1)


@asynccontextmanager
async def lifespan(app: FastAPI):
    pool.open(wait=True, timeout=30)
    yield
    pool.close()


app = FastAPI(title="Chai Counter API", lifespan=lifespan)


class Order(BaseModel):
    tea: str
    cups: int = Field(ge=1, le=20)


@app.get("/health")
def health():
    """Ready when the database answers. The shop can sell without the cache."""
    try:
        with pool.connection() as conn:
            conn.execute("SELECT 1")
    except Exception as e:
        raise HTTPException(503, f"not ready: {type(e).__name__}")
    return {"status": "ok"}


@app.get("/menu")
def menu():
    return MENU


@app.post("/orders", status_code=201)
def place_order(order: Order):
    if order.tea not in MENU:
        raise HTTPException(422, f"unknown tea, choose one of {sorted(MENU)}")
    total = MENU[order.tea] * order.cups
    with pool.connection() as conn:
        row = conn.execute(
            "INSERT INTO orders (tea, cups, total) VALUES (%s, %s, %s) RETURNING id, created_at",
            (order.tea, order.cups, total),
        ).fetchone()
    try:
        cache.incrby("cups_today", order.cups)
    except redis.RedisError:
        print(f"order {row[0]}: saved, but not counted", flush=True)   # a lost count must not stop an order
    return {"id": row[0], "tea": order.tea, "cups": order.cups, "total": total, "created_at": row[1].isoformat()}


@app.get("/orders")
def list_orders(limit: int = 20):
    with pool.connection() as conn:
        rows = conn.execute(
            "SELECT id, tea, cups, total, created_at FROM orders ORDER BY id DESC LIMIT %s", (min(limit, 100),)
        ).fetchall()
    return [{"id": r[0], "tea": r[1], "cups": r[2], "total": r[3], "created_at": r[4].isoformat()} for r in rows]


@app.get("/stats")
def stats():
    """Cups sold today. Comes from Redis, so it is fast; it resets if Redis loses its data."""
    try:
        return {"cups_today": int(cache.get("cups_today") or 0)}
    except redis.RedisError:
        return {"cups_today": None}
