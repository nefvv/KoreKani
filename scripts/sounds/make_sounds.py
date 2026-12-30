#!/usr/bin/env python3
"""Writes the app's feedback sounds (R29) into KoreKani/Resources/Sounds/.

Standard library only and deterministic: the same script gives the same bytes, so the sounds
need no licence. One family of soft marimba-like tones: a few sine partials, a quick attack and
an exponential decay, faded to zero at both ends.
"""
import math
import struct
import wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parents[2] / "KoreKani" / "Resources" / "Sounds"

# Partials of a marimba-like bar: (frequency ratio, level, decay speed-up).
SOFT = ((1.0, 1.0, 1.0), (2.0, 0.12, 2.0), (3.93, 0.08, 4.0))
BRIGHT = ((1.0, 1.0, 1.0), (2.0, 0.3, 1.6), (3.0, 0.12, 2.4), (3.93, 0.1, 3.5))

C5, D5, E4, G4, E5, G5, A5, C6, E6, G6 = (
    523.25, 587.33, 329.63, 392.00, 659.25, 783.99, 880.00, 1046.50, 1318.51, 1567.98)
C4 = 261.63

# name: (length in s, peak in dBFS, partials, [(start, frequency, decay time constant)])
SOUNDS = {
    "correct": (0.35, -6, SOFT, [(0.0, G5, 0.08), (0.10, 987.77, 0.10)]),
    "wrong": (0.35, -6, SOFT, [(0.0, G4, 0.08), (0.12, E4, 0.09)]),
    "retry": (0.18, -8, SOFT, [(0.0, D5, 0.045)]),
    "tap": (0.03, -20, SOFT, [(0.0, C6, 0.007)]),
    "finish": (0.8, -6, SOFT, [(0.0, C5, 0.14), (0.11, E5, 0.14), (0.22, G5, 0.15), (0.33, C6, 0.18)]),
    "levelUp": (1.2, -6, BRIGHT, [(0.0, C5, 0.16), (0.10, E5, 0.16), (0.20, G5, 0.17),
                                  (0.30, C6, 0.18), (0.45, E6, 0.2), (0.60, G6, 0.24),
                                  (0.60, C6, 0.24)]),
}


def render(length, peak_db, partials, notes):
    count = round(length * RATE)
    samples = [0.0] * count
    attack = 0.004
    release = min(0.04, length / 3)
    for start, frequency, decay in notes:
        first = round(start * RATE)
        for i in range(first, count):
            t = (i - first) / RATE
            rise = min(1.0, t / attack)
            samples[i] += rise * sum(
                level * math.exp(-t * speed / decay) * math.sin(2 * math.pi * frequency * ratio * t)
                for ratio, level, speed in partials)
    for i in range(count):
        left = (count - 1 - i) / RATE
        if left < release:
            samples[i] *= 0.5 - 0.5 * math.cos(math.pi * left / release)
    scale = 10 ** (peak_db / 20) * 32767 / max(abs(s) for s in samples)
    return [round(s * scale) for s in samples]


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    total = 0
    for name, spec in SOUNDS.items():
        data = render(*spec)
        path = OUT / f"cue-{name}.wav"
        with wave.open(str(path), "wb") as file:
            file.setnchannels(1)
            file.setsampwidth(2)
            file.setframerate(RATE)
            file.writeframes(struct.pack(f"<{len(data)}h", *data))
        size = path.stat().st_size
        total += size
        peak = 20 * math.log10(max(abs(s) for s in data) / 32767)
        print(f"{path.name}: {len(data) / RATE:.2f} s, peak {peak:.1f} dBFS, "
              f"first {data[0]}, last {data[-1]}, {size} B")
    print(f"total {total} B")


if __name__ == "__main__":
    main()
