#!/usr/bin/env python3
import colorsys
import json
import sys
from PIL import Image


def boost(r, g, b, sat_min=1.0, light_target=0.48):
    h, l, s = colorsys.rgb_to_hls(r / 255.0, g / 255.0, b / 255.0)
    s = max(s, sat_min)
    rr, gg, bb = colorsys.hls_to_rgb(h, light_target, min(1.0, s))
    return f"#{int(rr * 255):02x}{int(gg * 255):02x}{int(bb * 255):02x}"


def main():
    if len(sys.argv) < 2:
        print(json.dumps({"color": "#e60026"}))
        return
    path = sys.argv[1]
    try:
        img = Image.open(path).convert("RGB").resize((64, 64))
        buckets = {}
        for r, g, b in img.getdata():
            h, l, s = colorsys.rgb_to_hls(r / 255.0, g / 255.0, b / 255.0)
            if s < 0.16 or l < 0.06 or l > 0.94:
                continue
            key = int(h * 18) % 18
            score = (s ** 1.6) * (1.0 - abs(l - 0.45) * 0.7)
            if key not in buckets:
                buckets[key] = [0.0, 0.0, 0.0, 0.0]
            buckets[key][0] += score
            buckets[key][1] += r * score
            buckets[key][2] += g * score
            buckets[key][3] += b * score

        if not buckets:
            print(json.dumps({"color": "#e60026"}))
            return

        sc, rs, gs, bs = max(buckets.values(), key=lambda x: x[0])
        color = boost(rs / sc, gs / sc, bs / sc, sat_min=1.0, light_target=0.48)
        print(json.dumps({"color": color}))
    except Exception:
        print(json.dumps({"color": "#e60026"}))


if __name__ == "__main__":
    main()
