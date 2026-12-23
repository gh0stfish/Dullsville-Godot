"""Makes assets/audio/mus_menu.ogg: the game's theme, for the opening screen.

    python tools/audio/make_menu_theme.py

A slow piece for felt piano, upright bass, vibraphone and brushes. The tune is
the Dullsville one, C - Eb - F and up to G, that the piano in Todd's flat half
remembers when he opens the letter (mus_apartment). Here it climbs while the
bass creeps down underneath it a step at a time, and a clock-like C - Ab in the
middle of the piano doesn't move at all.

    bars  1- 8   piano and bass on their own
    bars  9-16   the same again: brushes come in, the vibraphone answers
    bars 17-24   it opens out, and the vibraphone has the tune
    bars 25-28   just the bass, low, asking the same question

How it loops: the file is all 28 bars and then the first two again. At the end
the game goes back to LOOP_FROM (it's in scripts/systems/sound.gd too), by which
time the two are the same, last echoes included.
"""
import numpy as np

from synth import (RATE, add, band_pass, burst, count, hertz, high_pass, in_room, low_pass, ringing,
                   room, save, shaped_noise, struck, times)

BEAT = 60.0 / 60.0
BAR = 4.0 * BEAT
BARS = 28
LOOP_FROM = 2.0 * BAR
LENGTH = BARS * BAR
SWING = 0.62          # where the "and" of a beat falls

rng = np.random.default_rng(1947)


# ---- the instruments -------------------------------------------------------------

def piano(note, seconds, hard):
    """A felt piano: strings a hair out of tune with each other, a soft hammer,
    and the wood of the case. `hard` 0-1 is how firmly it's played."""
    f = hertz(note)
    t = times(seconds + 1.2)
    stiff = 0.00022 * (f / 220.0) ** 1.1
    hit_at = 0.118
    sound = np.zeros(len(t))
    long = 11.0 * (220.0 / f) ** 0.55
    bright = 650.0 + 2300.0 * hard ** 1.3 + 0.55 * f
    for k in range(1, 26):
        pitch = f * k * np.sqrt(1.0 + stiff * k * k)
        if pitch > 9000.0:
            break
        loud = abs(np.sin(np.pi * k * hit_at)) / k ** 0.85 * np.exp(-pitch / bright)
        if loud < 0.0004:
            continue   # nobody would hear it
        fade = long / (1.0 + 0.32 * (k - 1) ** 1.15)
        for cents, share in ((-0.55, 0.36), (0.1, 0.36), (0.7, 0.28)):
            string = pitch * 2.0 ** ((cents + rng.uniform(-0.15, 0.15)) / 1200.0)
            phase = rng.uniform(0, 0.5)
            # It falls away fast at first, then hangs on.
            sound += ringing(string, fade * 0.42, len(t), 0.72 * share * loud, phase)
            sound += ringing(string, fade * 1.5, len(t), 0.28 * share * loud, phase)
    sound *= 1.0 - np.exp(-t / (0.0022 + 0.002 * (1.0 - hard)))
    # Felt on string, and the thump of the key bed.
    sound += 0.035 * hard * np.pad(burst(0.06, rng, 180, 1500, 0.002, 0.03), (0, len(t) - count(0.06)))
    sound += 0.05 * hard * np.pad(struck([[92, 1, 0.12], [147, 0.6, 0.09], [263, 0.3, 0.05]], 0.2, rng, 0.03),
                                  (0, len(t) - count(0.2)))
    # The damper comes down.
    sound *= np.where(t < seconds, 1.0, np.exp(-(t - seconds) / 0.11))
    return sound * (0.25 + 0.75 * hard)


def bass(note, seconds, hard, slide_from=None):
    """An upright bass, plucked: the finger pulls it a touch sharp, the low part
    blooms after the pluck, and the high part goes first."""
    f = hertz(note)
    t = times(seconds + 0.5)
    bend = 1.0 + 0.0045 * hard * np.exp(-t / 0.05)
    if slide_from:
        start = hertz(slide_from) / f
        bend *= 1.0 + (start - 1.0) * 0.5 * (1.0 - np.tanh((t - 0.1) / 0.03))
    turn = 2 * np.pi * np.cumsum(f * bend) / RATE
    sound = np.zeros(len(t))
    for k in range(1, 22):
        pitch = f * k
        if pitch > 2600.0:
            break
        loud = abs(np.sin(np.pi * k * 0.21)) / k ** 1.05 * np.exp(-pitch / (420.0 + 700.0 * hard))
        # The wooden body: strongest around 100 and 200 Hz, so small speakers hear it.
        loud *= 0.55 + 1.1 * np.exp(-((pitch - 105.0) / 45.0) ** 2) + 0.8 * np.exp(-((pitch - 205.0) / 70.0) ** 2)
        fade = 4.6 / (1.0 + 0.42 * (k - 1))
        bloom = 1.0 - np.exp(-t / (0.018 if k == 1 else 0.004))
        sound += loud * np.sin(turn * k * (1.0 + 0.00006 * k * k) + rng.uniform(0, 0.4)) * bloom * np.exp(-6.9 * t / fade)
    sound += 0.10 * hard * np.pad(burst(0.09, rng, 250, 1900, 0.003, 0.035), (0, len(t) - count(0.09)))
    sound *= np.where(t < seconds, 1.0, np.exp(-(t - seconds) / 0.06))
    return np.tanh(sound * 1.15) / 1.15 * (0.3 + 0.7 * hard)


def vibes(note, seconds, hard):
    """A vibraphone with soft mallets, its fans turning slowly."""
    f = hertz(note)
    t = times(seconds + 1.5)
    ring = 6.5 * (440.0 / f) ** 0.5
    fan = 1.0 - 0.26 * (0.5 + 0.5 * np.sin(2 * np.pi * 3.1 * t + rng.uniform(0, 6.28)))
    sound = np.sin(2 * np.pi * f * t) * np.exp(-6.9 * t / ring) * fan
    sound += 0.13 * hard * np.sin(2 * np.pi * f * 3.985 * t) * np.exp(-6.9 * t / 1.1)
    sound += 0.035 * hard * np.sin(2 * np.pi * f * 9.9 * t) * np.exp(-6.9 * t / 0.18)
    sound += 0.05 * hard * np.pad(burst(0.03, rng, 300, 1800, 0.001, 0.015), (0, len(t) - count(0.03)))
    sound *= 1.0 - np.exp(-t / 0.0018)
    sound *= np.where(t < seconds, 1.0, np.exp(-(t - seconds) / 0.25))
    return sound * (0.3 + 0.7 * hard)


def bowed(note, seconds):
    """A vibraphone bar bowed on its edge: it comes out of nowhere and sings."""
    f = hertz(note)
    t = times(seconds)
    swell = np.sin(np.pi * np.clip(t / seconds, 0, 1)) ** 1.6
    shake = 0.35 * np.cumsum(low_pass(rng.standard_normal(len(t)), 3.0)) / RATE * 2 * np.pi * 14.0
    sound = np.sin(2 * np.pi * f * t + shake) + 0.35 * np.sin(2 * np.pi * f * 1.0021 * t)
    sound += 0.05 * np.sin(2 * np.pi * f * 3.985 * t)
    hair = band_pass(rng.standard_normal(len(t)), f * 0.97, f * 1.03) * 1.2
    return (sound + hair) * swell


def brush_sweep(seconds, hard):
    """A brush drawn round the snare's skin."""
    t = times(seconds)
    skin = shaped_noise(len(t), rng, lambda f: (f / 2500.0) ** 0.6 / (1.0 + (f / 3800.0) ** 2.4))
    shape = np.sin(np.pi * (t / seconds) ** 0.75) ** 1.7
    wires = 1.0 + 0.25 * low_pass(rng.standard_normal(len(t)), 60.0) * 8.0
    return high_pass(skin * shape * wires, 500.0) * 0.16 * hard


def brush_tap(hard):
    """The same brush, dropped on it."""
    tap = burst(0.22, rng, 900, 6500, 0.004, 0.11) * 0.5
    tap += np.pad(struck([[182, 0.5, 0.10], [331, 0.25, 0.07]], 0.15, rng, 0.02), (0, count(0.22) - count(0.15)))
    return tap * 0.5 * hard


# ---- the music ---------------------------------------------------------------------

tracks = {name: np.zeros((count(LENGTH + 14.0), 2)) for name in ("piano", "bass", "vibes", "bowed", "brush")}


def when(bar, beat, loose=0.010):
    """Bar and beat (both from 1) in seconds, never exactly on it. An "and" (.5)
    swings."""
    whole = int(beat)
    part = beat - whole
    if abs(part - 0.5) < 1e-6:
        part = SWING
    return max((bar - 1) * BAR + (whole - 1 + part) * BEAT + float(np.clip(rng.normal(0.0, loose), -0.025, 0.025)), 0.0)


def play(track, sound, bar, beat, loud=1.0, pan=0.0, loose=0.010):
    add(tracks[track], sound, when(bar, beat, loose), loud, pan)


# Down a step at a time: F E Eb D Db, then Bb and C to turn round.
CREEP = [("F2", "C2"), ("E2", None), ("Eb2", None), ("D2", "Ab2"), ("Db2", "Ab2"), ("Bb1", "F2"), ("C2", None), ("C2", "G2")]
TICK = ["C4", "Ab3", "C4"]        # on the and of 1, 2 and 3
UNDER = {1: ["F3"], 2: ["E3"], 3: ["Eb3"], 4: ["D3", "F3"], 5: ["Db3", "F3"], 6: ["Db3", "F3"], 7: ["Bb2", "F3"], 8: ["Bb2", "E3"]}
# The tune: [bar, beat, note, beats, how hard]. The pedal's down through each
# climb, so C, Eb and F are still ringing when the top note lands, a touch late.
TUNE = [
    [1, 2, "C5", 3.1, 0.42], [1, 3, "Eb5", 2.1, 0.46], [1, 4, "F5", 1.15, 0.50], [2, 1.04, "G5", 3.8, 0.60],
    [3, 2, "C5", 3.1, 0.40], [3, 3, "Eb5", 2.1, 0.45], [3, 4, "F5", 1.15, 0.50], [4, 1.05, "Ab5", 2.3, 0.62], [4, 3, "G5", 0.8, 0.42], [4, 3.5, "F5", 1.7, 0.44],
    [5, 2, "F5", 3.1, 0.44], [5, 3, "G5", 1.2, 0.48], [5, 4, "Ab5", 1.2, 0.54], [6, 1.06, "C6", 2.4, 0.64], [6, 3, "Bb5", 1.1, 0.46], [6, 4, "Ab5", 1.2, 0.44],
    [7, 1, "G5", 1.7, 0.50], [7, 2.5, "F5", 0.7, 0.38], [7, 3, "E5", 2.3, 0.54], [8, 1, "Db5", 1.6, 0.46], [8, 2.5, "C5", 3.0, 0.42],
]


def verse(first, full):
    """Eight bars. `full` is the second time round, with company."""
    for i, (low, step) in enumerate(CREEP):
        bar = first + i
        play("bass", bass(low, 2.9 if step else 3.7, 0.62), bar, 1, 1.0)
        if step:
            play("bass", bass(step, 0.75, 0.40), bar, 4, 0.8)
        for beat, note in zip((1.5, 2.5, 3.5), TICK if i < 6 else ["C4", "Bb3", "C4" if i == 6 else "Bb3"]):
            play("piano", piano(note, 4.7 - beat, 0.20 + rng.uniform(0, 0.04)), bar, beat, 0.75, -0.18)
        for k, note in enumerate(UNDER[i + 1]):
            play("piano", piano(note, 3.4, 0.24), bar, 1 + 0.035 * k, 0.8, -0.28)
    for bar, beat, note, beats, hard in TUNE:
        play("piano", piano(note, beats * BEAT, hard), first + bar - 1, beat, 1.0, 0.16, 0.016)
    if not full:
        return
    # The vibraphone comes in while the piano is holding on: two notes, falling
    # with the bass each time.
    for bar, notes in ((2, ["E5", "C5"]), (4, ["D5", "Ab4"]), (6, ["F5", "Db5"])):
        play("vibes", vibes(notes[0], 1.8, 0.42), first + bar - 1, 3.5, 0.55, 0.42)
        play("vibes", vibes(notes[1], 2.8, 0.34), first + bar - 1, 4.5, 0.5, 0.42)
    brushes(first, 8)


def brushes(first, bars):
    for bar in range(first, first + bars):
        for beat, hard in ((1, 0.8), (3, 0.7)):
            play("brush", brush_sweep(1.75, hard * rng.uniform(0.9, 1.08)), bar, beat, 1.0, -0.22, 0.015)
        for beat, hard in ((2, 0.42), (4, 0.5)):
            play("brush", brush_tap(hard * rng.uniform(0.85, 1.1)), bar, beat, 1.0, -0.12, 0.008)


def middle(first):
    """It opens out for a moment, round by the major, and comes back worse."""
    chords = [
        ("Bb1", "F2", ["Db4", "F4", "Ab4"]), ("Eb2", "Bb1", ["Db4", "F4", "G4"]),
        ("Ab1", "Eb2", ["C4", "Eb4", "G4"]), ("Db2", "Ab2", ["C4", "F4", "Ab4"]),
        ("G1", "Db2", ["Bb3", "Db4", "F4"]), ("C2", "G2", ["Bb3", "Db4", "E4"]),
        ("F2", "C2", ["Ab3", "C4", "G4"]), ("F2", "C2", ["Ab3", "C4", "F4"]),
    ]
    for i, (low, step, notes) in enumerate(chords):
        bar = first + i
        play("bass", bass(low, 1.9, 0.64), bar, 1, 1.0)
        play("bass", bass(step, 1.0, 0.44), bar, 3, 0.85)
        # A little run into the next chord, now and then.
        if i in (1, 3, 5):
            next_low = chords[i + 1][0]
            play("bass", bass(next_low, 0.35, 0.34, slide_from=step), bar, 4.5, 0.7)
        for k, note in enumerate(notes):
            play("piano", piano(note, 2.4, 0.27), bar, 1.5 + 0.04 * k, 0.75, -0.25 + 0.12 * k)
            if i % 2 == 0:
                play("piano", piano(note, 1.2, 0.19), bar, 3.5 + 0.03 * k, 0.6, -0.25 + 0.12 * k)
    tune = [
        [1, 1.5, "F5", 1.3, 0.56], [1, 3, "Eb5", 0.7, 0.44], [1, 3.5, "Db5", 0.9, 0.44], [2, 1, "C5", 3.4, 0.52],
        [3, 1.5, "Eb5", 1.3, 0.54], [3, 3, "Db5", 0.7, 0.42], [3, 3.5, "C5", 0.9, 0.42], [4, 1, "Ab4", 3.4, 0.50],
        [5, 1.5, "Db5", 1.3, 0.52], [5, 3, "C5", 0.7, 0.42], [5, 3.5, "Bb4", 0.9, 0.42], [6, 1, "E5", 1.9, 0.60], [6, 3, "Db5", 1.6, 0.44],
        [7, 1, "C5", 4.5, 0.46],
    ]
    for bar, beat, note, beats, hard in tune:
        play("vibes", vibes(note, beats * BEAT, hard), first + bar - 1, beat, 1.0, 0.25, 0.016)
    # The piano, way up, remembering how it started.
    for beat, note in ((2, "C6"), (3, "Eb6"), (4, "F6")):
        play("piano", piano(note, 5.1 - beat, 0.26), first + 7, beat, 0.7, 0.3, 0.02)
    brushes(first, 7)


def ending(first):
    """The bass asks it, alone. A bowed note hangs over it, then nothing."""
    play("piano", piano("G6", 3.5, 0.28), first, 1.05, 0.7, 0.3)
    for bar, beat, note, beats, hard in ((1, 2, "C2", 1.0, 0.5), (1, 3, "Eb2", 1.0, 0.52), (1, 4, "F2", 1.0, 0.55), (2, 1, "G2", 3.2, 0.62),
                                         (3, 2, "C2", 1.0, 0.44), (3, 3, "Eb2", 1.0, 0.46), (3, 4, "D2", 1.0, 0.46), (4, 1, "Db2", 2.0, 0.5), (4, 3, "C2", 1.6, 0.42)):
        play("bass", bass(note, beats * BEAT, hard), first + bar - 1, beat, 1.0, 0.0, 0.014)
    for bar in (2, 4):
        for beat, note in zip((1.5, 2.5), ("C4", "Ab3")):
            play("piano", piano(note, 1.4, 0.18), first + bar - 1, beat, 0.7, -0.18)


verse(1, False)
verse(9, True)
middle(17)
ending(25)
for bar, note, bars, loud, pan in ((2, "E6", 1.6, 0.30, -0.5), (6, "C6", 1.7, 0.30, 0.5), (12, "D6", 1.5, 0.30, -0.5),
                                   (22, "E6", 1.4, 0.26, 0.5), (26, "B5", 1.8, 0.42, -0.4)):
    add(tracks["bowed"], bowed(note, bars * BAR), (bar - 1) * BAR, loud, pan)

# ---- the mix -------------------------------------------------------------------------

BALANCE = {"piano": 1.0, "bass": 0.50, "vibes": 0.40, "bowed": 0.10, "brush": 0.26}
INTO_ROOM = {"piano": 0.55, "bass": 0.10, "vibes": 0.70, "bowed": 1.2, "brush": 0.28}
echo = room(3.8, 1.5, np.random.default_rng(12), wait=0.028)

dry = sum(tracks[name] * BALANCE[name] for name in tracks)
send = sum(tracks[name] * BALANCE[name] * INTO_ROOM[name] for name in tracks)
once = dry + 0.62 * in_room(high_pass(send, 140.0), echo)

# Round again: whatever is still ringing at the end carries on over the start.
whole = np.zeros((count(LENGTH + LOOP_FROM), 2))
whole[:len(once)] += once[:len(whole)]
whole[count(LENGTH):] += once[:len(whole) - count(LENGTH)]

whole = high_pass(whole, 32.0)
whole = low_pass(whole, 11000.0, 1)
whole = whole / np.abs(whole).max() * 1.1
whole = np.tanh(whole)                      # rounds off the loudest notes, like tape
# The last half second runs into the sound just before LOOP_FROM, to the sample.
join = count(0.5)
end, back = len(whole), count(LOOP_FROM)
mix = np.linspace(0.0, 1.0, join)[:, None]
whole[end - join:] = whole[end - join:] * (1.0 - mix) + whole[back - join:back] * mix

if __name__ == "__main__":
    save("mus_menu", whole, -1.5, 0.55)
