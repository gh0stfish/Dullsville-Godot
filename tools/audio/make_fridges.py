"""Makes assets/audio/amb_fridges.wav: the shop's fridges humming on their own,
for closing time. The other sounds come from the Phaser version of Dullsville
(its tools/audio made every one by code; nothing is sampled or downloaded).

    python tools/audio/make_fridges.py
"""
import array
import math
import random
import sys
import wave
from pathlib import Path

RATE = 22050
SECONDS = 12      # whole cycles of every hum below fit in it, so it loops
OVERLAP = 2       # the noise is cross-faded over the join
PEAK = 0.4

rng = random.Random(3)
length = RATE * SECONDS

# The compressor: low noise.
noise = []
level = low = 0.0
smooth = 1.0 - math.exp(-2.0 * math.pi * 260.0 / RATE)
for i in range(length + RATE * OVERLAP):
    level = level * 0.985 + rng.uniform(-1.0, 1.0) * 0.12
    low += (level - low) * smooth
    noise.append(low)
for i in range(RATE * OVERLAP):
    share = i / (RATE * OVERLAP)
    noise[i] = noise[i] * math.sqrt(share) + noise[length + i] * math.sqrt(1.0 - share)

# The mains hum. (hertz, loudness); the 100.25 beats slowly against the 100.
HUMS = [(50.0, 0.30), (100.0, 0.34), (100.25, 0.16), (150.0, 0.13), (200.0, 0.09), (300.0, 0.05)]
sound = []
for i in range(length):
    t = i / RATE
    hum = sum(loud * math.sin(2.0 * math.pi * hertz * t) for hertz, loud in HUMS)
    sound.append(hum * 0.55 + noise[i] * 0.55)

most = max(abs(s) for s in sound)
data = array.array("h", (round(s / most * PEAK * 32767) for s in sound))
if sys.byteorder == "big":
    data.byteswap()
path = Path(__file__).resolve().parents[2] / "assets/audio/amb_fridges.wav"
with wave.open(str(path), "wb") as out:
    out.setnchannels(1)
    out.setsampwidth(2)
    out.setframerate(RATE)
    out.writeframes(data.tobytes())
rms = math.sqrt(sum((s / 32768) ** 2 for s in data) / length)
print(path.name, SECONDS, "s, loudness", round(20 * math.log10(rms), 1), "dB")
