"""Ask one image three questions, with a real, empty database behind it."""
import json, sys, threading, time, urllib.error, urllib.request
import uvicorn
from app.main import app

def ask(path, data=None, method=None):
    r = urllib.request.Request("http://127.0.0.1:8000" + path, json.dumps(data).encode() if data else None, {"Content-Type": "application/json"}, method=method)
    try:
        with urllib.request.urlopen(r, timeout=5) as a: return a.status, json.load(a)
    except urllib.error.HTTPError as e: return e.code, None

def check(text, good):
    print("ok  " if good else "FAIL", text)
    if not good: sys.exit(1)

threading.Thread(target=uvicorn.Server(uvicorn.Config(app, log_level="error")).run, daemon=True).start()
for _ in range(50):
    try: urllib.request.urlopen("http://127.0.0.1:8000/", timeout=1); break
    except OSError: time.sleep(0.2)
check("healthy, with an empty table", ask("/health")[0] == 200)
check("a loan is saved, and in the list", (ask("/loans", {"book": "Test", "reader": "Robot"})[1] or {}).get("reader") in [l["reader"] for l in ask("/loans")[1]])
check("the book comes back", ask("/loans/1", method="DELETE")[0] == 200 and ask("/loans")[1] == [])
