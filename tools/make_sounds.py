#!/usr/bin/env python3
"""Generate the game's sound effects. Standard library only.

    python3 tools/make_sounds.py
"""
import math
import struct
import wave
from pathlib import Path

RATE = 44_100
OUT = Path(__file__).resolve().parent.parent / "SquishSquash/Resources/Audio"

# Each note: start, length, first pitch (Hz), last pitch, loudness.
SOUNDS = {
    "sfx_tap": [(0, 0.06, 900, 700, 0.5)],
    "sfx_drop": [(0, 0.16, 420, 170, 0.8)],
    "sfx_merge": [(0, 0.16, 392, 440, 0.7), (0.07, 0.24, 587, 659, 0.7)],
    "sfx_victory": [(0.10 * i, 0.55, f, f, 0.5) for i, f in enumerate((523, 659, 784, 1047))],
    "sfx_game_over": [(0.20 * i, 0.45, f, f * 0.97, 0.6) for i, f in enumerate((392, 330, 262))],
}


def render(notes):
    samples = [0.0] * int(RATE * (max(start + length for start, length, *_ in notes) + 0.02))
    for start, length, first, last, loudness in notes:
        phase = 0.0
        count = int(RATE * length)
        for i in range(count):
            t = i / count
            phase += 2 * math.pi * first * (last / first) ** t / RATE
            attack = min(1, i / (RATE * 0.004))
            tone = math.sin(phase) + 0.25 * math.sin(2 * phase) + 0.08 * math.sin(3 * phase)
            samples[int(RATE * start) + i] += tone * attack * math.exp(-5 * t) * (1 - t) * loudness
    peak = max(map(abs, samples))
    return [s / peak * 0.6 for s in samples]


for name, notes in SOUNDS.items():
    samples = render(notes)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(struct.pack(f"<{len(samples)}h", *(int(s * 32767) for s in samples)))
    print(f"{name}.wav  {len(samples) / RATE:.2f} s")
