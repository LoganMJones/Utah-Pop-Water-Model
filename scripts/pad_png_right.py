#!/usr/bin/env python3
"""Append white pixels on the right of a PNG (no plot content changes)."""
import sys
from pathlib import Path

try:
    from PIL import Image
except ImportError:
    sys.stderr.write("Pillow not installed; skipping pad\n")
    sys.exit(0)

path = Path(sys.argv[1])
pad = int(sys.argv[2])
im = Image.open(path).convert("RGBA")
w, h = im.size
out = Image.new("RGBA", (w + pad, h), (255, 255, 255, 255))
out.paste(im, (0, 0))
out.save(path)
