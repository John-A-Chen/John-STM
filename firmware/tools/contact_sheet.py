"""Puts the pictures from a test run on one page: python tools/contact_sheet.py folder out.png [prefix]"""
import sys
from pathlib import Path
from PIL import Image
files = sorted(p for p in Path(sys.argv[1]).glob("*.bmp") if not p.stem.startswith("window"))
n, s, g = 5, 300, 10
sheet = Image.new("RGB", (n * (s + g) + g, ((len(files) + n - 1) // n) * (s + g) + g), "#444")
for i, f in enumerate(files):
    sheet.paste(Image.open(f).convert("RGB").resize((s, s), Image.LANCZOS), (g + i % n * (s + g), g + i // n * (s + g)))
sheet.save(sys.argv[2])
