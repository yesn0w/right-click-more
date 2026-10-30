#!/usr/bin/env python3
"""Resize the transparent macOS master directly into all AppIcon slots with sips."""
import json
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
source = root / "Artwork/AppIcon-macOS.png"
catalog = root / "App/Assets.xcassets"
icons = catalog / "AppIcon.appiconset"
if not source.is_file():
    raise SystemExit("Missing Artwork/AppIcon-macOS.png")
icons.mkdir(parents=True, exist_ok=True)
info = {"version": 1}
images = []
for size in (16, 32, 128, 256, 512):
    for scale in (1, 2):
        pixels = size * scale
        name = f"icon_{size}x{size}@{scale}x.png"
        subprocess.run(["sips", "-z", str(pixels), str(pixels), str(source),
                        "--out", str(icons / name)], check=True, stdout=subprocess.DEVNULL)
        images.append({"idiom": "mac", "size": f"{size}x{size}",
                       "scale": f"{scale}x", "filename": name})
(catalog / "Contents.json").write_text(json.dumps({"info": info}, indent=2) + "\n")
(icons / "Contents.json").write_text(json.dumps({"images": images, "info": info}, indent=2) + "\n")
print("Created 10 macOS AppIcon assets from the optimized transparent master.")
