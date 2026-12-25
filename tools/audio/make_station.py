"""The sounds of Dullsville station (Chapter 1, mission 3).

  door_button    the train door's button: a small plastic click
  door_beeps     the beeps before the doors shut
  train_away     the train pulling out, over the rail joints, until it's gone
  amb_station    morning at the station: open air and a few birds, nothing else

  uv run --with numpy --with scipy --with soundfile tools/audio/make_station.py [one or more of them]
"""

import sys

import numpy as np

from synth import (RATE, add, band_pass, burst, count, drift, high_pass, in_room, low_pass, room, save, soften_ends,
                   struck, times)

rng = np.random.default_rng(31)


def door_button():
    down = struck([(1900, 0.5, 0.03), (3100, 0.3, 0.02), (620, 0.6, 0.04)], 0.16, rng, 0.02)
    sound = np.zeros(count(0.2))
    sound[:len(down)] += down
    tick = burst(0.03, rng, 1500, 6000, 0.0005, 0.012) * 0.25
    sound[:len(tick)] += tick
    back = struck([(2400, 0.25, 0.02), (900, 0.25, 0.03)], 0.08, rng, 0.02)
    at = count(0.085)
    sound[at:at + len(back)] += back * 0.6
    return soften_ends(sound)


def door_beeps():
    """A little sounder behind a grille: rough and thin, not a pure tone."""
    sound = np.zeros(count(2.1))
    for i in range(6):
        t = times(0.13)
        tone = np.sign(np.sin(2 * np.pi * 1870 * t)) * 0.5 + np.sin(2 * np.pi * 1870 * t)
        tone = band_pass(tone, 1200, 5200) * np.minimum(t / 0.004, 1) * np.minimum((0.13 - t) / 0.02, 1)
        at = count(0.05 + i * 0.29)
        sound[at:at + len(tone)] += tone
    wet = in_room(sound, room(0.5, 0.25, rng))
    return soften_ends(np.column_stack([sound, sound]) + wet * 0.02)


def train_away():
    """Rolling and rail joints, quicker as it goes and further off. No hum."""
    seconds = 19.0
    t = times(seconds)
    speed = np.minimum(1.1 * t, 14.0)                 # metres a second
    gone = np.cumsum(speed) / RATE                    # metres
    near = 1.0 / (1.0 + (gone / 26.0) ** 1.7)
    track = np.zeros((len(t), 2))
    for side in range(2):
        noise = rng.standard_normal(len(t))
        low = band_pass(noise, 70, 420) * 1.1
        bright = band_pass(noise, 500, 2600) * 0.5 * near      # what goes first with distance
        track[:, side] = (low + bright) * np.minimum(speed / 9.0, 1.0) ** 1.2 * near
    joint = 9.0
    while joint < gone[-1]:
        at = np.searchsorted(gone, joint) / RATE
        loud = 1.0 / (1.0 + (joint / 26.0) ** 1.7)
        v = max(1.5, np.interp(at, t, speed))
        for axle in (0.0, 2.1):
            clack = struck([(95, 1.0, 0.12), (240, 0.7, 0.07), (610, 0.35 * loud, 0.04)], 0.2, rng, 0.05)
            clack += burst(0.2, rng, 300, 2500, 0.001, 0.03) * 0.3 * loud
            add(track, clack, at + axle / v, loud * 0.75, 0.25)
        joint += 9.0
    hiss = burst(1.3, rng, 1800, 7000, 0.02, 1.1) * 0.35       # the brakes letting go
    add(track, hiss, 0.05, 0.6, 0.0)
    fade = np.clip((seconds - t) / 5.0, 0, 1) ** 1.5
    return soften_ends(track * fade[:, None], 0.01, 0.2)


def chirp(notes, rough=0.0):
    """One bird's phrase: notes are [start hertz, end hertz, seconds, loudness, gap after]."""
    parts = []
    for start, end, long, loud, gap in notes:
        t = np.linspace(0, 1, count(long))
        bend = start + (end - start) * t + np.sin(np.pi * t) * (start * 0.05)
        turn = 2 * np.pi * np.cumsum(bend) / RATE
        tone = np.sin(turn + rough * np.sin(2 * np.pi * 38 * t * long)) + 0.08 * np.sin(2 * turn)
        parts += [tone * np.sin(np.pi * t) ** 0.7 * loud, np.zeros(count(gap))]
    return np.concatenate(parts)


def blackbird():
    notes = []
    for _ in range(rng.integers(4, 7)):
        a = rng.uniform(1700, 2700)
        notes.append((a, a * rng.uniform(0.82, 1.22), rng.uniform(0.09, 0.24), rng.uniform(0.6, 1), rng.uniform(0.02, 0.09)))
    for _ in range(rng.integers(2, 5)):                       # the scratchy bit at the end
        a = rng.uniform(4200, 6200)
        notes.append((a, a * rng.uniform(0.8, 1.2), 0.05, 0.25, 0.02))
    return chirp(notes)


def sparrow():
    notes = []
    for _ in range(rng.integers(2, 6)):
        a = rng.uniform(3300, 4100)
        notes.append((a, a * 0.8, rng.uniform(0.05, 0.08), rng.uniform(0.5, 1), rng.uniform(0.12, 0.3)))
    return chirp(notes, 1.2)


def pigeon():
    notes = [(430, 470, 0.22, 0.7, 0.06), (500, 480, 0.5, 1.0, 0.1), (450, 430, 0.35, 0.8, 0.12)]
    return chirp(notes, 2.0)


def amb_station():
    seconds, over = 48.0, 3.0
    n = count(seconds + over)
    track = np.zeros((n, 2))
    for side in range(2):                                      # air in the trees, coming and going
        noise = rng.standard_normal(n)
        track[:, side] = (low_pass(band_pass(noise, 180, 1400, 1), 1800) * 0.05
                          + band_pass(noise, 2500, 6000, 1) * 0.012) * drift(n, rng, 9, 0.5)
    birds = np.zeros((n, 2))
    at = 1.0
    while at < seconds - 3.5:
        kind = rng.random()
        far = rng.uniform(0.25, 1.0)
        song = blackbird() * 0.26 if kind < 0.5 else sparrow() * 0.16 if kind < 0.88 else pigeon() * 0.2
        add(birds, song, at, far, rng.uniform(-0.8, 0.8))
        at += len(song) / RATE + rng.uniform(0.7, 4.2)
    track += birds + in_room(birds, room(1.3, 0.7, rng, wait=0.03)) * 0.012
    track = high_pass(track, 90)
    lap = count(over)                                          # the end runs over into the start
    ramp = np.linspace(0, 1, lap)[:, None]
    track[:lap] = track[:lap] * np.sqrt(ramp) + track[-lap:] * np.sqrt(1 - ramp)
    return track[:-lap]


SOUNDS = {"door_button": (door_button, -4), "door_beeps": (door_beeps, -6), "train_away": (train_away, -3),
          "amb_station": (amb_station, -8)}
for name in sys.argv[1:] or SOUNDS:
    make, peak = SOUNDS[name]
    save(name, make(), peak)
