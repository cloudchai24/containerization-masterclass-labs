"""The cousin's kitchen screen. It asks the api for the orders, keeps a photo of each order in the cache, and shows a small page."""
import json, os, socket, threading, time, urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

LISTEN = "127.0.0.1"   # who may talk to the page?
KEEP = None            # how many seconds to keep a photo. None means for ever
API, CACHE = "http://api:8000/orders?limit=100", ("cache", 6379)
orders, done = [], set()


def keep_photo(number):
    """Save one photo in Redis. Our practice photo is 256 KB of random data."""
    words = [b"SET", b"photo:%d" % number, os.urandom(256 * 1024)] + ([b"EX", b"%d" % KEEP] if KEEP else [])
    with socket.create_connection(CACHE, timeout=2) as s:
        s.sendall(b"*%d\r\n" % len(words) + b"".join(b"$%d\r\n%s\r\n" % (len(w), w) for w in words))
        return s.recv(100).startswith(b"+OK")


def watch():
    global orders
    while True:
        try:
            orders = json.load(urllib.request.urlopen(API, timeout=5))
        except OSError as e:
            print("api:", getattr(getattr(e, "reason", e), "strerror", None) or e, flush=True)
        for order in reversed(orders):
            try:
                if order["id"] not in done and keep_photo(order["id"]):
                    done.add(order["id"])
            except OSError:
                break       # no cache, no photo. The cousin did not write a log line here
        time.sleep(1)


class Page(BaseHTTPRequestHandler):
    def do_GET(self):
        lines = [f"#{o['id']}  {o['cups']} x {o['tea']}" for o in orders[:3]] or ["no orders"]
        self.send_response(200)
        self.end_headers()
        self.wfile.write(("Kitchen screen\n" + "\n".join(lines) + "\n").encode())

    def log_message(self, *args):
        pass


threading.Thread(target=watch, daemon=True).start()
ThreadingHTTPServer((LISTEN, 8000), Page).serve_forever()
