"""Checks that the STM32 program drew the same screens as the quick simulator.

    python tools/compare.py build/shots/sim build/shots/firmware

The clock is skipped because the two start at different times."""
import sys
from pathlib import Path
from PIL import Image, ImageChops

SAME = ["01-start", "04-timer", "07-timer-reset", "08-settings", "09-sound-off", "11-picture", "12-picture-again", "14-charging", "17-battery-empty"]
bad = 0
for name in SAME:
    a, b = (Image.open(Path(folder) / f"{name}.bmp").convert("RGB") for folder in sys.argv[1:3])
    diff = sum(1 for p in ImageChops.difference(a, b).convert("L").tobytes() if p)
    blank = a.getbbox() is None or b.getbbox() is None
    bad += bool(diff or blank)
    print(f"{'FAIL' if diff or blank else 'ok  '} {name}: {'blank' if blank else f'{diff} pixels differ'}")
sys.exit(bad > 0)
