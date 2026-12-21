#!/usr/bin/env python3
"""Generate clean looping synth ambient tracks for different Doom-Hyprland rooms."""
import math
import os
import struct
import wave


def synth_loop(path: str, base_freqs: list[float], bpm_pulse: float, seconds: float = 12.0, sr: int = 22050):
    n = int(sr * seconds)
    samples = bytearray()
    for i in range(n):
        t = i / sr
        env_loop = 0.5 - 0.5 * math.cos(2.0 * math.pi * t / seconds)
        # Smooth seamless chord pad + gentle rhythmic pulse
        pad = 0.0
        for idx, f in enumerate(base_freqs):
            detune = 1.0 + 0.002 * math.sin(2.0 * math.pi * (0.2 + 0.1 * idx) * t)
            pad += math.sin(2.0 * math.pi * f * detune * t) * (0.45 / len(base_freqs))
            pad += math.sin(2.0 * math.pi * (f * 2.0) * t) * (0.10 / len(base_freqs))
        pulse = 0.65 + 0.35 * math.sin(2.0 * math.pi * bpm_pulse * t)
        val = pad * pulse * (0.35 + 0.65 * min(1.0, env_loop * 3.0))
        s16 = max(-32767, min(32767, int(val * 12000)))
        samples += struct.pack("<h", s16)

    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(samples)


def main():
    out = os.path.join(os.path.dirname(__file__), "pk3_base", "music")
    synth_loop(os.path.join(out, "M_HUB.wav"), [110.0, 164.81, 196.0, 246.94], 0.5)   # A minor9 meditative pad
    synth_loop(os.path.join(out, "M_CONF.wav"), [98.0, 146.83, 174.61, 220.0], 0.75)  # G minor warm synth
    synth_loop(os.path.join(out, "M_CODE.wav"), [130.81, 196.0, 233.08, 293.66], 1.0) # C minor9 cyber pulse
    print("Generated room music tracks in", out)


if __name__ == "__main__":
    main()
