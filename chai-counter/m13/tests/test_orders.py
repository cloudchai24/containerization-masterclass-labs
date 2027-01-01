"""Runs inside the API image, against a real throwaway database and cache."""
import sys

from app.main import Order, health, place_order, pool
from fastapi import HTTPException


def check(name, good, got):
    print("ok  " if good else "FAIL", name, "->", got)
    return good


def coffee():
    try:
        return place_order(Order(tea="coffee", cups=1))
    except HTTPException as error:
        return error.status_code


pool.open(wait=True, timeout=30)
try:
    state, total, refused = health(), place_order(Order(tea="masala", cups=2))["total"], coffee()
finally:
    pool.close()

results = [
    check("the app is healthy", state == {"status": "ok"}, state["status"]),
    check("two masala cost 60", total == 60, total),
    check("coffee is refused", refused == 422, refused),
]
sys.exit(0 if all(results) else 1)
