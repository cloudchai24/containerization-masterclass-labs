"""The cousin's change for "Your turn": the app now needs a phone number. Run it once, in the root of chai-counter."""
from pathlib import Path

app = Path("api/app/main.py")
text = app.read_text()
text = text.replace(
    'REDIS_URL = os.getenv("REDIS_URL", "redis://cache:6379/0")\n',
    'REDIS_URL = os.getenv("REDIS_URL", "redis://cache:6379/0")\nSHOP_PHONE = os.environ["SHOP_PHONE"]  # no default: the app stops without it\n',
)
text += '\n\n@app.get("/phone")\ndef phone():\n    return {"phone": SHOP_PHONE}\n'
app.write_text(text)

test = Path("test.sh")
test.write_text(test.read_text().replace("  -e PYTHONPATH=/srv \\\n", "  -e PYTHONPATH=/srv -e SHOP_PHONE=12345 \\\n"))
