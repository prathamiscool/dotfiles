#!/usr/bin/env python3
import colorsys
import json
import sys
from PIL import Image


def natural_tune(r, g, b):
    h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
    # Preserve the image's mood instead of forcing 100% neon saturation:
    # lift dull grays gently, cap harsh oversaturation, keep luminous value.
    if s < 0.08:
        s = 0.0
    else:
        s = max(0.40, min(0.86, s * 1.05))
    v = max(0.80, min(0.95, v * 1.12 if v < 0.74 else v))
    rr, gg, bb = colorsys.hsv_to_rgb(h, s, v)
    return f"#{int(rr * 255):02x}{int(gg * 255):02x}{int(bb * 255):02x}"


def dominant_color(pixels):
    # Quantize into 24 perceptual hue buckets, weighted gently by chroma * brightness
    # so large atmospheric regions beat tiny high-saturation shadow artifacts.
    buckets = {}
    neutral_sum = [0.0, 0.0, 0.0, 0.0]

    for r, g, b in pixels:
        mx = max(r, g, b)
        mn = min(r, g, b)
        chroma = (mx - mn) / 255.0
        val = mx / 255.0

        if chroma < 0.08 or val < 0.14:
            if 0.18 <= val <= 0.92:
                neutral_sum[0] += 1.0
                neutral_sum[1] += r
                neutral_sum[2] += g
                neutral_sum[3] += b
            continue

        h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
        if v > 0.96 and s < 0.18:
            continue

        key = int(h * 24) % 24
        # Sub-linear chroma weighting favors dominant scene color over tiny neon specks
        score = (chroma ** 0.75) * (0.45 + 0.55 * v)
        if key not in buckets:
            buckets[key] = [0.0, 0.0, 0.0, 0.0]
        buckets[key][0] += score
        buckets[key][1] += r * score
        buckets[key][2] += g * score
        buckets[key][3] += b * score

    if not buckets:
        if neutral_sum[0] > 0:
            n = neutral_sum[0]
            return natural_tune(neutral_sum[1] / n, neutral_sum[2] / n, neutral_sum[3] / n)
        return "#d8d2cc"

    # Merge immediate neighboring hue buckets (smoothed 3-bin window) so split hues still win fairly
    best_score = -1.0
    best_rgb = (220.0, 210.0, 210.0)
    for k in buckets:
        total = 0.0
        rs = gs = bs = 0.0
        for d, w in ((-1, 0.45), (0, 1.0), (1, 0.45)):
            nk = (k + d) % 24
            if nk in buckets:
                sc, r_sum, g_sum, b_sum = buckets[nk]
                total += sc * w
                rs += r_sum * w
                gs += g_sum * w
                bs += b_sum * w
        if total > best_score and total > 0:
            best_score = total
            best_rgb = (rs / total, gs / total, bs / total)

    return natural_tune(*best_rgb)


def main():
    if len(sys.argv) < 2:
        print(json.dumps({"top": "#e60026", "bottom": "#e60026", "color": "#e60026"}))
        return
    path = sys.argv[1]
    try:
        img = Image.open(path).convert("RGB").resize((80, 80), Image.Resampling.BILINEAR)
        w, h = img.size
        px = list(img.getdata())
        top_px = px[: int(h * 0.56) * w]
        bot_px = px[int(h * 0.44) * w :]

        overall = dominant_color(px)
        top_col = dominant_color(top_px) if top_px else overall
        bot_col = dominant_color(bot_px) if bot_px else overall
        print(json.dumps({"top": top_col, "bottom": bot_col, "color": overall}))
    except Exception:
        print(json.dumps({"top": "#e60026", "bottom": "#e60026", "color": "#e60026"}))


if __name__ == "__main__":
    main()
