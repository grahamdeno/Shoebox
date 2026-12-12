#!/usr/bin/env python3
"""Writes design/tokens.json from the code, so the tokens never drift from what the app draws (GD-22).

Reads Shared/Theme.swift (palette, the adaptive colors, Metrics) and Shared/Surface.swift (TypeRamp).
Run from the repo root: python3 Scripts/tokens_from_theme.py
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
theme = (ROOT / "Shared/Theme.swift").read_text()
surface = (ROOT / "Shared/Surface.swift").read_text()


def hexstr(v):
    return "#" + v[2:].upper().rjust(6, "0")


palette, stone_palette = {}, {}
for name, plum, stone in re.findall(r"static let (\w+) = themed\((0x[0-9A-Fa-f]{6}), stone: (0x[0-9A-Fa-f]{6})\)", theme):
    palette[name] = hexstr(plum)
    stone_palette[name] = hexstr(stone)
for name, value in re.findall(r"static let (\w+) = Color\(UIColor\(hex: (0x[0-9A-Fa-f]{6})\)\)", theme):
    palette[name] = hexstr(value)

colors = {"plum": {}, "stone": {}}
pattern = r"static let (\w+) = adaptive\(light: (0x\w+), dark: (0x\w+), stoneLight: (0x\w+), stoneDark: (0x\w+)(?:, highContrast: true)?\)"
for name, _light, dark, _stone_light, stone_dark in re.findall(pattern, theme):
    # Shoebox is Plum, always (GD-17): only the dark values are drawn.
    colors["plum"][name] = hexstr(dark)
    colors["stone"][name] = hexstr(stone_dark)

metrics = {name: float(v) for name, v in re.findall(r"static let (\w+): CGFloat = ([0-9.]+)", theme.split("enum Metrics")[1])}
ramp_block = surface.split("enum TypeRamp")[1].split("\n}")[0]
ramp = {name: float(v) for name, v in re.findall(r"static let (\w+): CGFloat = ([0-9.]+)", ramp_block)}

if not (palette and colors["plum"] and metrics and ramp):
    sys.exit("Couldn't read Theme.swift or Surface.swift; nothing written.")


def clean(d):
    return {k: (int(v) if isinstance(v, float) and v.is_integer() else v) for k, v in d.items()}


tokens = {
    "name": "Shoebox",
    "version": "3.0",
    "source": "Written by Scripts/tokens_from_theme.py from Shared/Theme.swift and Shared/Surface.swift. Don't edit by hand.",
    "scheme": "dark only (Plum, always)",
    "palette": palette,
    "stonePalette": stone_palette,
    "color": colors,
    "font": {"family": "SF Pro (system)", "size": clean(ramp), "weight": {"regular": 400, "medium": 500, "semibold": 600, "bold": 700}},
    "radius": clean({k.replace("Radius", ""): v for k, v in metrics.items() if k.endswith("Radius")}),
    "touchMin": clean(metrics).get("touchMin", 44),
}
out = ROOT / "design/tokens.json"
out.write_text(json.dumps(tokens, indent=2) + "\n")
print(f"Wrote {out.relative_to(ROOT)}: {len(palette)} palette colors, {len(colors['plum'])} roles, {len(ramp)} type sizes.")
