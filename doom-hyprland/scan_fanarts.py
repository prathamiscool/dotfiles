#!/usr/bin/env python3
"""Scan ~/.config/doom-hyprland/fanarts for animated GIF/WebP clips and exact loop durations."""
import json
from pathlib import Path
from PIL import Image

FANARTS_DIR = Path(__file__).resolve().parent / "fanarts"
EXTS = {".gif", ".webp", ".apng", ".png"}


def main():
    FANARTS_DIR.mkdir(parents=True, exist_ok=True)
    items = []
    for p in sorted(FANARTS_DIR.iterdir(), key=lambda x: x.name.lower()):
        if not p.is_file() or p.suffix.lower() not in EXTS:
            continue
        dur_ms = 2600
        try:
            with Image.open(p) as im:
                nf = getattr(im, "n_frames", 1)
                if nf > 1:
                    total = 0
                    for fi in range(nf):
                        im.seek(fi)
                        total += im.info.get("duration", 60) or 60
                    dur_ms = total
        except Exception:
            pass
        hold_ms = max(2600, dur_ms)
        items.append({"file": p.as_uri(), "holdMs": hold_ms})
    print(json.dumps(items))


if __name__ == "__main__":
    main()
