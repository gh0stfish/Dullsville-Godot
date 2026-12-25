"""The sounds of the motel (Chapter 1, mission 4).

  phone_blip_0..4  the teenager's game, from a phone's little speaker
  phone_lose       she lost
  breaker_on       a breaker flipped: a fat plastic clack
  breaker_trip     it snaps straight back, with a spark
  panel_open       a little metal door on its hinge
  toolbox          a hand among the tools
  wire_pick, wire_join, wire_wrong   the junction box
  screw_turn_0..2, screw_bite   the screw in it, turning and done up
  keys             a key on a tag, off its hook
  tap_drip_0..2    the tap in Room 3
  knock            on Room 3's door

  uv run --with numpy --with scipy --with soundfile tools/audio/make_motel.py [one or more of them]
"""

import sys

import numpy as np

from synth import RATE, add, band_pass, burst, count, in_room, room, save, soften_ends, struck, times

rng = np.random.default_rng(44)


def layers(seconds, *parts):
    """Puts (seconds in, loudness, sound) together."""
    sound = np.zeros(count(seconds))
    for at, loud, part in parts:
        start = count(at)
        part = part[:len(sound) - start]
        sound[start:start + len(part)] += part * loud
    return sound


def speaker(sound):
    """Out of a phone: nothing low, a bit of rattle."""
    thin = band_pass(sound, 900, 5200)
    wet = in_room(thin, room(0.35, 0.2, rng))
    return soften_ends(np.column_stack([thin, thin]) + wet * 0.015)


def slash(low, high, seconds):
    t = times(seconds)
    noise = rng.standard_normal(len(t))
    sweep = np.linspace(0, 1, len(t))
    return (band_pass(noise, low, low * 2.2) * (1 - sweep) + band_pass(noise, high, high * 1.8) * sweep) * np.sin(np.pi * sweep) ** 1.5


def blip(kind):
    if kind == 0:       # a sword through the air, and a hit
        return speaker(layers(0.4, (0, 1.2, slash(900, 2600, 0.14)), (0.13, 0.9, struck([(1150, 1, 0.05), (2700, 0.5, 0.06)], 0.15, rng, 0.05)),
                              (0.13, 0.7, burst(0.1, rng, 900, 4000, 0.001, 0.05))))
    if kind == 1:       # two hits
        hit = burst(0.09, rng, 800, 3600, 0.001, 0.05)
        return speaker(layers(0.36, (0, 0.9, hit), (0.14, 1.0, hit[::1])))
    if kind == 2:       # something picked up: a glassy tick
        return speaker(struck([(2100, 0.6, 0.16), (3300, 0.4, 0.12), (4600, 0.2, 0.08)], 0.3, rng, 0.02))
    if kind == 3:       # just thumbs on the glass
        tap = struck([(1300, 0.5, 0.015), (480, 0.6, 0.02)], 0.05, rng, 0.05)
        return speaker(layers(0.34, (0, 0.6, tap), (0.09, 0.5, tap), (0.15, 0.6, tap), (0.26, 0.5, tap)))
    return speaker(layers(0.5, (0, 1.0, slash(2200, 1000, 0.3)), (0.1, 0.5, struck([(1700, 0.6, 0.2), (2560, 0.4, 0.15)], 0.3, rng, 0.02))))


def phone_lose():
    """A big thud on a tiny speaker, and things falling down."""
    fall = [(0.18 + i * 0.11, 0.5 - i * 0.07, struck([(1900 / (1 + i * 0.22), 1, 0.09), (3100 / (1 + i * 0.22), 0.4, 0.06)], 0.2, rng, 0.02)) for i in range(5)]
    return speaker(layers(1.1, (0, 1.1, burst(0.3, rng, 700, 3000, 0.002, 0.2)), *fall))


def clack(low):
    return struck([(low, 1.0, 0.05), (low * 2.3, 0.6, 0.035), (low * 5.1, 0.35, 0.02), (low * 8.7, 0.2, 0.012)], 0.16, rng, 0.02)


def breaker_on():
    dry = layers(0.4, (0, 0.35, clack(420)), (0.035, 1.0, clack(230)), (0.035, 0.5, burst(0.06, rng, 1200, 6000, 0.0005, 0.02)))
    return soften_ends(np.column_stack([dry, dry]) + in_room(dry, room(0.45, 0.2, rng)) * 0.02)


def breaker_trip():
    spark = np.zeros(count(0.2))
    for _ in range(26):
        at = int(rng.random() ** 1.8 * len(spark) * 0.8)
        bit = burst(0.012, rng, 2500, 11000, 0.0003, 0.006) * rng.uniform(0.3, 1.2)
        spark[at:at + len(bit)] += bit[:len(spark) - at]
    dry = layers(0.5, (0, 0.9, spark), (0.03, 1.1, clack(260)), (0.03, 0.7, burst(0.08, rng, 900, 6000, 0.0005, 0.03)))
    return soften_ends(np.column_stack([dry, dry]) + in_room(dry, room(0.45, 0.2, rng)) * 0.02)


def panel_open():
    tin = [(610, 0.6, 0.12), (1340, 0.5, 0.1), (2250, 0.35, 0.07), (3900, 0.15, 0.04)]
    return soften_ends(layers(0.5, (0, 0.7, struck(tin, 0.2, rng, 0.03)), (0.05, 0.12, burst(0.3, rng, 1500, 4200, 0.05, 0.3)),
                              (0.33, 0.35, struck(tin, 0.17, rng, 0.05))))


def toolbox():
    sound = [(0, 0.8, struck([(340, 0.8, 0.07), (910, 0.5, 0.08), (2100, 0.3, 0.05)], 0.2, rng, 0.03))]
    for at in np.sort(rng.uniform(0.12, 0.62, 9)):
        pitch = rng.uniform(1400, 4200)
        sound.append((at, rng.uniform(0.15, 0.45), struck([(pitch, 0.8, 0.09), (pitch * 1.62, 0.5, 0.07), (pitch * 2.4, 0.25, 0.05)], 0.2, rng, 0.04)))
    return soften_ends(layers(0.85, *sound))


def wire_pick():
    return soften_ends(layers(0.14, (0, 0.5, burst(0.05, rng, 700, 3000, 0.004, 0.04)), (0.03, 0.4, struck([(1250, 0.6, 0.02), (2800, 0.3, 0.015)], 0.08, rng, 0.04))))


def wire_join():
    """The screw bites: a click, a turn, a click."""
    tick = struck([(1700, 0.7, 0.025), (3600, 0.4, 0.018), (760, 0.5, 0.03)], 0.09, rng, 0.03)
    return soften_ends(layers(0.34, (0, 0.8, tick), (0.07, 0.16, burst(0.12, rng, 2000, 5000, 0.03, 0.12)), (0.19, 1.0, tick)))


def wire_wrong():
    """It pings back against the metal."""
    return soften_ends(layers(0.3, (0, 0.3, slash(1200, 700, 0.09)), (0.07, 0.7, struck([(520, 0.8, 0.05), (1230, 0.4, 0.05), (2150, 0.2, 0.04)], 0.2, rng, 0.03))))


def screw_turn():
    """Half a turn: brass creaking in its thread, a few dry little ticks close together."""
    sound = []
    for i, at in enumerate(np.sort(rng.uniform(0.0, 0.13, 7))):
        pitch = rng.uniform(1500, 2300)
        sound.append((at, rng.uniform(0.2, 0.5), struck([(pitch, 0.6, 0.012), (pitch * 1.9, 0.35, 0.01), (560, 0.5, 0.014)], 0.05, rng, 0.05)))
    sound.append((0, 0.14, burst(0.16, rng, 1300, 3400, 0.04, 0.14)))
    return soften_ends(layers(0.22, *sound))


def screw_bite():
    """It won't go any further: a short groan, and the blade knocks in the slot."""
    knock_ = struck([(410, 0.9, 0.04), (980, 0.6, 0.035), (2300, 0.3, 0.02)], 0.12, rng, 0.03)
    return soften_ends(layers(0.36, (0, 0.2, burst(0.14, rng, 700, 2200, 0.05, 0.1)), (0.13, 1.0, knock_), (0.19, 0.4, knock_)))


def keys():
    sound = []
    for at in [0.0, 0.05, 0.11, 0.2, 0.24, 0.36, 0.47]:
        pitch = rng.uniform(2600, 4700)
        sound.append((at, rng.uniform(0.3, 0.8) * (1 - at), struck([(pitch, 0.8, 0.13), (pitch * 1.47, 0.5, 0.1), (pitch * 2.09, 0.3, 0.06)], 0.25, rng, 0.04)))
    return soften_ends(layers(0.8, *sound))


def tap_drip():
    """A drop into a basin with a little water in it: the plip is a bubble closing."""
    t = times(0.22)
    low = rng.uniform(620, 760)
    pitch = low + low * 0.9 * (1 - np.exp(-t / 0.018))
    plip = np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * np.exp(-t / 0.022) * np.minimum(t / 0.002, 1)
    dry = layers(0.6, (0, 0.25, burst(0.03, rng, 1800, 7000, 0.0006, 0.012)), (0.012, 0.9, plip), (0.09, 0.18, plip))
    return soften_ends(np.column_stack([dry, dry]) + in_room(dry, room(0.5, 0.35, rng)) * 0.03)


def knock():
    """Two quick ones, a pause, then a third, as if somebody nearly changed their mind."""
    def rap(loud):
        wood = struck([(168, 1.0, 0.09), (292, 0.8, 0.07), (510, 0.5, 0.045), (930, 0.25, 0.025), (1750, 0.12, 0.012)], 0.2, rng, 0.03)
        return (wood + np.pad(burst(0.02, rng, 500, 2600, 0.0006, 0.012), (0, len(wood) - count(0.02))) * 0.35) * loud
    dry = layers(1.7, (0, 1, rap(0.9)), (0.19, 1, rap(1.0)), (1.05, 1, rap(0.6)))
    return soften_ends(np.column_stack([dry, dry]) + in_room(dry, room(0.45, 0.2, rng)) * 0.02)


SOUNDS = {f"phone_blip_{i}": (lambda i=i: blip(i), -6) for i in range(5)}
SOUNDS.update({"phone_lose": (phone_lose, -4), "breaker_on": (breaker_on, -4), "breaker_trip": (breaker_trip, -4),
               "panel_open": (panel_open, -6), "toolbox": (toolbox, -5), "wire_pick": (wire_pick, -8),
               "wire_join": (wire_join, -6), "wire_wrong": (wire_wrong, -6), "keys": (keys, -6), "knock": (knock, -4)})
SOUNDS.update({"screw_bite": (screw_bite, -5), **{f"screw_turn_{i}": (screw_turn, -7) for i in range(3)}})
SOUNDS.update({f"tap_drip_{i}": (tap_drip, -8) for i in range(3)})
for name in sys.argv[1:] or SOUNDS:
    make, peak = SOUNDS[name]
    save(name, make(), peak)
