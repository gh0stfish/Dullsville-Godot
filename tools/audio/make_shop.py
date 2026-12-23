"""Makes the sound of the shop (it replaces the old amb_store and amb_fridges):

    python tools/audio/make_shop.py

  amb_store      the empty room: air from the ceiling vents, and two fridges.
                 One hums away at the back, the other cuts in and out.
  amb_fridges    the same room after closing. The vents are off, so there's
                 just the fridges, and for a while hardly even those.
  pick_*_0/1     what the shoppers do: a crisp packet, a cereal box, tins,
                 bottles, the fridge door, the freezer lid, a carrier bag.
                 They're played where a shopper really is picking something up
                 (scripts/npc/brains/shopper_brain.gd), so nothing repeats.

Both backgrounds are 64 seconds and join up with their own start.
"""
import numpy as np

from synth import (RATE, add, as_loud_as, band_pass, burst, count, crackle, drift, high_pass, in_room, low_pass, room,
                   save, shaped_noise, soften_ends, struck, times)

SECONDS = 64.0
rng = np.random.default_rng(88)
small_room = room(0.75, 0.35, np.random.default_rng(5), early=((0.011, 0.5, -0.4), (0.019, 0.35, 0.5), (0.031, 0.25, 0.0)))


# ---- the room ----------------------------------------------------------------------

def air():
    """The vents: each side of the shop hears its own."""
    def balance(f):
        body = (f / 160.0) ** 1.2 / (1.0 + (f / 210.0) ** 2.3)
        duct = 1.0 + 0.7 * np.exp(-((f - 190.0) / 40.0) ** 2) + 0.45 * np.exp(-((f - 430.0) / 90.0) ** 2)
        return body * duct / (1.0 + (f / 5200.0) ** 3)
    n = count(SECONDS)
    both, left, right = (shaped_noise(n, rng, balance) for _ in range(3))
    track = np.column_stack([both * 0.6 + left * 0.8, both * 0.6 + right * 0.8])
    return track * np.column_stack([drift(n, rng, 7, 0.13), drift(n, rng, 7, 0.13)])


def fridge(motor, on=None, off=None):
    """A fridge's compressor: a motor on springs inside a tin box, and a fan.
    With `on` and `off` (seconds) it starts with a shudder and stops with a
    longer one, and the bottles on the shelves tell you about it."""
    n = count(SECONDS)
    t = times(SECONDS)
    motor = round(motor * SECONDS) / SECONDS     # whole turns, so it loops
    speed = np.ones(n)
    if on is not None:
        speed = np.clip((t - on) / 0.4, 0.0, 1.0) * np.clip((off + 0.55 - t) / 0.55, 0.0, 1.0)
        speed = np.sin(speed * np.pi / 2.0)
    turn = 2 * np.pi * np.cumsum(motor * (0.35 + 0.65 * speed)) / RATE if on is not None else 2 * np.pi * motor * t
    hum = np.zeros(n)
    for k in range(1, 23):
        pitch = motor * k
        # The tin box rings with some of it and swallows the rest.
        loud = 1.0 / k ** 0.9 * (0.35 + np.exp(-((pitch - 147.0) / 45.0) ** 2) + 0.7 * np.exp(-((pitch - 295.0) / 60.0) ** 2))
        loud *= rng.uniform(0.5, 1.1) * (0.4 if k == 1 else 1.0)
        hum += loud * np.sin(turn * k + rng.uniform(0, 6.28)) * drift(n, rng, 9 + k, min(0.12 + 0.03 * k, 0.6))
    fan = shaped_noise(n, rng, lambda f: (f / 350.0) / (1.0 + (f / 420.0) ** 2.6))
    fan *= 1.0 + 0.12 * np.sin(2 * np.pi * round(23.0 * SECONDS) / SECONDS * t)
    sound = hum * 0.5 + fan * 0.22
    sound = sound / np.sqrt(np.mean(sound ** 2)) * speed ** 1.5
    if on is None:
        return sound
    # Rocking on its springs as it catches, and as it lets go.
    for start, knocks, gap in ((on + 0.05, 3, 0.10), (off + 0.12, 6, 0.135)):
        at = start
        for k in range(knocks):
            fade = 0.62 ** k
            knock = struck([[58, 1.0, 0.16], [131, 0.7, 0.10], [287, 0.3, 0.06], [540, 0.12, 0.04]], 0.25, rng, 0.05)
            put(sound, knock * 2.4 * fade, at)
            for _ in range(rng.integers(1, 4)):
                put(sound, clink(0.05, 0.12) * 0.2 * fade * rng.uniform(0.3, 1.0), at + rng.uniform(0.0, 0.07))
            at += gap * rng.uniform(0.9, 1.12) * (1.0 + 0.07 * k)
    return sound


def put(track, sound, at):
    start = count(at)
    end = min(start + len(sound), len(track))
    track[start:end] += sound[:end - start]


def clink(short, long):
    """Two bottles touching."""
    base = rng.uniform(1750, 2350)
    return struck([[base, 1.0, long], [base * 1.62, 0.7, long * 0.8], [base * 2.41, 0.45, long * 0.55],
                   [base * 3.37, 0.25, short], [base * 0.52, 0.2, short]], long * 1.3, rng, 0.03)


def cooling(at):
    """Metal settling once the motor's off."""
    tick = struck([[rng.uniform(900, 1500), 1.0, 0.03], [rng.uniform(2300, 3300), 0.6, 0.02]], 0.06, rng, 0.05)
    return at, tick


def background(name, vents, fridges, ticks, peak):
    track = air() * vents
    for sound, loud, pan in fridges:
        add(track, sound, 0.0, loud, pan)
    dry = track.copy()
    for at in ticks:
        add(track, cooling(at)[1], at, rng.uniform(0.02, 0.05), rng.uniform(-0.6, 0.0))
    # The echo is worked out on two rounds, so the start has the end's in it.
    twice = np.vstack([track, track])
    track = track + 0.35 * in_room(twice, small_room)[len(track):]
    save(name, high_pass(np.vstack([track, track]), 45.0)[len(track):], peak, 0.45)


# ---- the shoppers --------------------------------------------------------------------

def packet():
    """Crisps: taken by the corner, turned over to look at."""
    grab = crackle(0.16, rng, 700, 1700, 9500, lambda s: np.exp(-s * 4.0))
    look = crackle(rng.uniform(0.28, 0.4), rng, 420, 2200, 10500, lambda s: 0.55 * np.sin(np.pi * s) ** 2)
    return join([(grab, 0.0, 1.0), (look, rng.uniform(0.17, 0.24), 1.0), (shelf_knock(0.4), 0.02, 0.5)])


def box():
    """A cereal box: slid off the shelf, and what's in it shifting."""
    slide = burst(0.17, rng, 450, 2600, 0.07, 0.12) * 0.5
    hollow = struck([[196, 1.0, 0.09], [318, 0.8, 0.07], [507, 0.5, 0.05], [905, 0.2, 0.03]], 0.14, rng, 0.05)
    flakes = crackle(0.32, rng, 520, 1200, 5200, lambda s: 0.4 * np.sin(np.pi * s ** 0.6) ** 2)
    return join([(slide, 0.0, 0.8), (hollow, 0.13, 0.55), (flakes, 0.15, 0.6)])


def tin():
    """A full tin: dull, and it knocks the next one along."""
    def knock(loud):
        dull = struck([[640, 1.0, 0.07], [1480, 0.7, 0.10], [2730, 0.45, 0.08], [4300, 0.2, 0.05]], 0.14, rng, 0.05)
        return dull * loud
    scrape = burst(0.10, rng, 1800, 6500, 0.03, 0.07) * 0.22
    return join([(knock(0.6), 0.0, 1.0), (scrape, 0.02, 1.0), (knock(0.9), rng.uniform(0.11, 0.17), 1.0), (shelf_knock(0.5), 0.12, 0.6)])


def bottle():
    return join([(clink(0.06, 0.22), 0.0, 0.5), (clink(0.05, 0.16), rng.uniform(0.07, 0.12), 0.28),
                 (shelf_knock(0.7), 0.01, 0.7), (burst(0.09, rng, 900, 3500, 0.03, 0.05), 0.03, 0.12)])


def fridge_door():
    """The rubber seal lets go, a bottle comes out, and the door falls shut."""
    seal = burst(0.13, rng, 130, 900, 0.012, 0.09)
    lip = burst(0.05, rng, 1400, 4200, 0.003, 0.03)
    shut = struck([[72, 1.0, 0.16], [118, 0.8, 0.12], [231, 0.45, 0.08], [446, 0.2, 0.05]], 0.3, rng, 0.05)
    closes = rng.uniform(1.15, 1.4)
    parts = [(seal, 0.0, 0.9), (lip, 0.0, 0.22), (clink(0.05, 0.18), rng.uniform(0.48, 0.6), 0.22), (burst(0.22, rng, 200, 1100, 0.16, 0.05), closes - 0.17, 0.25),
             (shut, closes, 0.9), (burst(0.06, rng, 160, 900, 0.004, 0.04), closes, 0.6)]
    for k in range(4):
        parts.append((clink(0.04, 0.12), closes + 0.02 + 0.05 * k + rng.uniform(0, 0.03), 0.09 * 0.7 ** k))
    return join(parts)


def freezer_lid():
    """The glass lid on its runners, a frosty bag, and back again."""
    def slide(seconds):
        t = times(seconds)
        roll = shaped_noise(len(t), rng, lambda f: (f / 400.0) / (1.0 + (f / 700.0) ** 2.2))
        bumps = 1.0 + 0.7 * np.maximum(low_pass(rng.standard_normal(len(t)), 28.0) * 12.0, -1.0)
        return roll * np.sin(np.pi * (t / seconds) ** 0.8) ** 0.8 * bumps * 0.22
    stop = struck([[163, 1.0, 0.08], [402, 0.5, 0.06], [1180, 0.2, 0.05]], 0.16, rng, 0.05)
    bag = crackle(0.32, rng, 480, 1500, 8000, lambda s: 0.5 * np.sin(np.pi * s) ** 1.5)
    back = rng.uniform(0.98, 1.12)
    return join([(slide(0.36), 0.0, 1.0), (stop, 0.35, 0.45), (bag, 0.5, 0.8), (slide(0.32), back, 0.85), (stop, back + 0.31, 0.6)])


def carrier_bag():
    first = crackle(0.22, rng, 900, 2800, 12500, lambda s: 0.6 * np.sin(np.pi * s) ** 1.2)
    second = crackle(0.3, rng, 600, 2400, 11500, lambda s: 0.45 * np.exp(-s * 2.5))
    drop = struck([[142, 1.0, 0.07], [260, 0.5, 0.05]], 0.12, rng, 0.05)
    return join([(first, 0.0, 1.0), (second, rng.uniform(0.24, 0.3), 1.0), (drop, 0.27, 0.35)])


def shelf_knock(loud):
    return struck([[176, 1.0, 0.06], [389, 0.5, 0.05], [815, 0.25, 0.035]], 0.1, rng, 0.06) * loud * 0.6


def join(parts):
    """[sound, when, how loud] each, with a bit of the shop around them."""
    whole = np.zeros(max(count(at) + len(sound) for sound, at, _ in parts) + count(0.35))
    for sound, at, loud in parts:
        put(whole, sound * loud, at)
    whole = whole + 0.22 * in_room(whole, small_room).mean(axis=1)
    return soften_ends(high_pass(whole, 70.0), 0.0005, 0.12)


if __name__ == "__main__":
    background("amb_store", 1.0, ((fridge(48.6), 0.32, 0.55), (fridge(49.1, 9.0, 41.0), 0.85, -0.5)), (43.0, 44.7, 48.2), -9.0)
    background("amb_fridges", 0.09, ((fridge(48.6, 27.0, 55.0), 0.45, 0.55), (fridge(49.1, 4.0, 31.0), 0.85, -0.5)),
               (33.2, 35.0, 56.9, 58.1, 61.5), -9.0)
    for name, make in {"packet": packet, "box": box, "tin": tin, "bottle": bottle, "fridge": fridge_door,
                       "freezer": freezer_lid, "bag": carrier_bag}.items():
        for take in range(2):
            save(f"pick_{name}_{take}", as_loud_as(make(), -22.0), None, 0.5)
