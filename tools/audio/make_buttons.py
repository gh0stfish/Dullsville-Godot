"""Makes the sounds of the menus and buttons:

    python tools/audio/make_buttons.py

Everything on screen is paper on a desk, so that's what they are: a pencil, a
typewriter and a case folder, close up and quiet.

  ui_move        a row lights up: a pencil point touching the page
  ui_select_0-2  picking one: a typewriter key (three takes, so it never rattles
                 off the same one twice)
  ui_back        stepping back, closing: the page put down again
  ui_open        the pause folder being opened
  ui_tap_0/1     an on-screen note pressed: a fingertip on paper
  ui_stamp       New game: the case is stamped
"""
import numpy as np

from synth import as_loud_as, band_pass, burst, count, crackle, high_pass, in_room, room, save, soften_ends, struck, times

rng = np.random.default_rng(1953)
# A small room with a desk in it: you hardly hear it, but without it they'd
# sound glued on.
study = room(0.32, 0.16, np.random.default_rng(8), early=((0.0017, 0.5, 0.0), (0.0068, 0.35, 0.0), (0.0115, 0.2, 0.0)))


def join(parts, echo=0.16, seconds=0.1):
    whole = np.zeros(max(count(at) + len(sound) for sound, at, _ in parts) + count(seconds))
    for sound, at, loud in parts:
        whole[count(at):count(at) + len(sound)] += sound * loud
    whole = whole + echo * in_room(whole, study).mean(axis=1)
    return soften_ends(high_pass(whole, 80.0), 0.0003, 0.05)


def desk(loud=1.0):
    """The wood underneath it all. (Phones can't play the low half of a knock, so
    there's enough above 400 Hz to hear it on one.)"""
    return struck([[128, 0.5, 0.07], [246, 0.7, 0.055], [431, 0.9, 0.045], [718, 0.7, 0.03], [1160, 0.35, 0.02]], 0.11, rng, 0.05) * loud


def pencil():
    point = burst(0.012, rng, 1500, 5200, 0.0006, 0.007)
    lead = struck([[1240, 0.5, 0.016], [2650, 0.3, 0.010]], 0.025, rng, 0.04)
    graze = crackle(0.035, rng, 2600, 2200, 7000, lambda s: 0.5 * (1.0 - s))
    return join([(point, 0.0, 0.8), (lead, 0.0, 0.35), (graze, 0.004, 0.3), (desk(), 0.0, 0.22)], 0.14, 0.05)


def key():
    """Down goes the key, up comes the type bar, and it hits paper on rubber."""
    lever = struck([[1870, 0.5, 0.018], [3120, 0.4, 0.013], [4710, 0.25, 0.009]], 0.03, rng, 0.05)
    hits = rng.uniform(0.013, 0.019)
    slug = burst(0.03, rng, 700, 4300, 0.0006, 0.014)
    platen = struck([[172, 0.5, 0.05], [291, 0.6, 0.045], [523, 0.8, 0.03], [890, 0.7, 0.022], [1510, 0.4, 0.014]], 0.09, rng, 0.04)
    rest = struck([[1420, 0.5, 0.02], [2380, 0.4, 0.014]], 0.03, rng, 0.05)
    return join([(lever, 0.0, 0.30), (slug, hits, 1.1), (platen, hits, 0.5), (rest, hits + rng.uniform(0.062, 0.078), 0.10)])


def swish(seconds, low, high, lean):
    """A sheet moving through the air. lean > 1 gets there late, < 1 early."""
    t = times(seconds) / seconds
    return band_pass(rng.standard_normal(len(t)), low, high) * np.sin(np.pi * t ** lean) ** 2


def put_down():
    lands = 0.085
    pat = burst(0.05, rng, 250, 2200, 0.002, 0.03)
    settle = crackle(0.07, rng, 700, 1800, 6500, lambda s: 0.4 * (1.0 - s))
    return join([(swish(0.10, 700, 3800, 1.7), 0.0, 0.22), (pat, lands, 0.55), (desk(), lands, 0.55), (settle, lands, 0.3)])


def folder():
    lift = crackle(0.05, rng, 700, 900, 4500, lambda s: 0.6 * (1.0 - s))
    lands = 0.165
    card = struck([[139, 1.0, 0.07], [262, 0.7, 0.05], [488, 0.35, 0.035]], 0.1, rng, 0.05)
    return join([(lift, 0.0, 0.5), (swish(0.17, 500, 3000, 1.2), 0.01, 0.28), (card, lands, 0.6), (burst(0.04, rng, 350, 2600, 0.002, 0.025), lands, 0.35)])


def fingertip():
    pad = burst(0.03, rng, 380, 2100, 0.0025, 0.02)
    paper = crackle(0.04, rng, 900, 2000, 7500, lambda s: 0.35 * (1.0 - s))
    return join([(pad, 0.0, 0.6), (desk(), 0.001, 0.6), (paper, 0.002, 0.3)], 0.14, 0.05)


def stamp():
    """Rubber and a wooden handle, leant on."""
    lands = 0.03
    rubber = burst(0.05, rng, 260, 2300, 0.0015, 0.03)
    block = struck([[104, 0.8, 0.12], [187, 0.8, 0.09], [338, 0.8, 0.06], [590, 0.6, 0.045], [1020, 0.3, 0.025]], 0.2, rng, 0.03)
    spring = struck([[2140, 0.4, 0.03], [3460, 0.25, 0.02]], 0.05, rng, 0.04)
    peel = crackle(0.05, rng, 900, 1500, 6000, lambda s: 0.5 * s)
    return join([(spring, 0.0, 0.10), (rubber, lands, 0.7), (block, lands, 1.0), (peel, lands + 0.17, 0.22), (spring, lands + 0.2, 0.05)], 0.22, 0.2)


if __name__ == "__main__":
    sounds = {"ui_move": pencil, "ui_select_0": key, "ui_select_1": key, "ui_select_2": key, "ui_back": put_down,
              "ui_open": folder, "ui_tap_0": fingertip, "ui_tap_1": fingertip, "ui_stamp": stamp}
    for name, make in sounds.items():
        save(name, as_loud_as(make(), -20.0), None)
