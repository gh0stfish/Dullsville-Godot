"""The workshop the make_*.py scripts share: noise, struck and plucked things,
rooms, and saving. Everything is worked out from how the real thing behaves (a
string, a metal bar, a compressor); nothing is sampled or downloaded.

The game's other sounds come from the Phaser version of Dullsville, whose own
tools/audio made them by code too.

They need three packages:   pip install numpy scipy soundfile
"""
from pathlib import Path

import numpy as np
import soundfile
from scipy.signal import butter, fftconvolve, sosfilt

RATE = 44100
AUDIO = Path(__file__).resolve().parents[2] / "assets/audio"
NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def count(seconds):
    return int(round(seconds * RATE))


def times(seconds):
    return np.arange(count(seconds)) / RATE


def hertz(note):
    """"Ab4" -> 415.3"""
    step = NAMES[note[0]] + {"b": -1, "#": 1}.get(note[1], 0) + 12 * (int(note[-1]) + 1)
    return 440.0 * 2.0 ** ((step - 69) / 12.0)


def level(decibels):
    return 10.0 ** (decibels / 20.0)


# ---- noise -------------------------------------------------------------------

def shaped_noise(samples, rng, loudness_at):
    """Noise with any balance of low and high: loudness_at(hertz) says how loud
    each pitch is. It joins up with its own start, so it can loop as it is."""
    pitches = np.fft.rfftfreq(samples, 1.0 / RATE)
    waves = loudness_at(np.maximum(pitches, 1.0)) * np.exp(2j * np.pi * rng.random(len(pitches)))
    waves[0] = 0.0
    noise = np.fft.irfft(waves, samples)
    return noise / np.sqrt(np.mean(noise ** 2))


def drift(samples, rng, cycles, depth):
    """A slow wander around 1.0 that also joins up with its own start."""
    t = np.linspace(0.0, 1.0, cycles * 64 + 1)     # it's slow: a few points will do
    wander = sum(np.sin(2 * np.pi * (k * t + rng.random())) / np.sqrt(k) * rng.uniform(0.5, 1.0)
                 for k in range(1, cycles + 1))
    wander = np.interp(np.arange(samples) / samples, t, wander)
    return 1.0 + depth * wander / np.abs(wander).max()


# ---- filters -----------------------------------------------------------------

def low_pass(sound, pitch, order=2):
    return sosfilt(butter(order, pitch, "low", fs=RATE, output="sos"), sound, axis=0)


def high_pass(sound, pitch, order=2):
    return sosfilt(butter(order, pitch, "high", fs=RATE, output="sos"), sound, axis=0)


def band_pass(sound, low, high, order=2):
    return sosfilt(butter(order, [low, high], "band", fs=RATE, output="sos"), sound, axis=0)


# ---- things that ring ----------------------------------------------------------

def ringing(pitch, fade, samples, loud=1.0, phase=0.0):
    """One pure tone dying away, 60 dB in `fade` seconds. (The same as sin times
    exp, but worked out in blocks, which is many times faster.)"""
    block = 1024
    turn = (2j * np.pi * pitch - 6.9 / fade) / RATE
    blocks = samples // block + 1
    wave = np.outer(np.exp(turn * block * np.arange(blocks)), np.exp(turn * np.arange(block)))
    return (wave.ravel()[:samples] * (loud * np.exp(1j * phase))).imag


def struck(modes, seconds, rng=None, spread=0.0):
    """Something hit: modes are [hertz, loudness, seconds to die away by 60 dB].
    `spread` moves each a little, so no two hits are quite the same."""
    samples = count(seconds)
    sound = np.zeros(samples)
    for pitch, loud, fade in modes:
        if rng is not None:
            pitch *= 1.0 + rng.uniform(-spread, spread)
            loud *= 1.0 + rng.uniform(-4, 4) * spread
        sound += ringing(pitch, fade, samples, loud, 0.0 if rng is None else rng.uniform(0, 0.6))
    ramp = count(0.0006)
    sound[:ramp] *= np.linspace(0.0, 1.0, ramp)
    return sound


def burst(seconds, rng, low, high, rise=0.001, fade=0.02):
    """A short puff of noise between two pitches."""
    t = times(seconds)
    noise = band_pass(rng.standard_normal(len(t) + 400), low, high)[400:]
    return noise * np.minimum(t / rise, 1.0) * np.exp(-6.9 * np.maximum(t - rise, 0.0) / fade)


def crackle(seconds, rng, per_second, low, high, swell):
    """Paper and plastic: lots of tiny creases giving way, most of them quiet.
    swell(0..1) is how hard it's being handled as it goes."""
    n = count(seconds)
    sound = np.zeros(n + 800)
    for _ in range(rng.poisson(per_second * seconds)):
        share = rng.random()
        loud = swell(share) * rng.pareto(2.2)
        size = count(rng.uniform(0.0008, 0.005))
        crease = rng.standard_normal(size) * np.exp(-np.linspace(0, 6, size))
        at = int(share * (n - 1))
        sound[at:at + size] += crease[:len(sound) - at] * min(loud, 5.0)
    return band_pass(sound, low, high)[:n]


# ---- putting it together ---------------------------------------------------------

def add(track, sound, at, loud=1.0, pan=0.0):
    """Puts a sound on a stereo track. pan: -1 left, 1 right."""
    start = count(at)
    if start < 0:
        sound, start = sound[-start:], 0
    end = min(start + len(sound), len(track))
    if end <= start:
        return
    angle = (pan + 1.0) * np.pi / 4.0
    piece = sound[:end - start] * loud * np.sqrt(2.0)
    track[start:end, 0] += piece * np.cos(angle)
    track[start:end, 1] += piece * np.sin(angle)


def room(seconds_low, seconds_high, rng, early=(), wait=0.0):
    """The echo of a room, for in_room(). Low notes hang on longer than high ones."""
    t = times(max(seconds_low, seconds_high) * 1.15)
    echo = np.zeros((len(t), 2))
    edges = [40, 250, 700, 1800, 4200, 9000]
    for band in range(len(edges) - 1):
        share = band / (len(edges) - 2)
        fade = seconds_low + (seconds_high - seconds_low) * share
        for side in range(2):
            noise = band_pass(rng.standard_normal(len(t)), edges[band], edges[band + 1])
            echo[:, side] += noise * np.exp(-6.9 * t / fade) * (1.0 - 0.45 * share)
    build = count(0.02)
    echo[:build] *= np.linspace(0.0, 1.0, build)[:, None]
    echo = np.vstack([np.zeros((count(wait), 2)), echo])
    echo /= np.sqrt((echo ** 2).sum(axis=0).mean())
    for at, loud, pan in early:
        add(echo, np.array([1.0]), at, loud, pan)
    return echo


def in_room(track, echo):
    """Just the echo of `track` (as long as the track): mix it in to taste."""
    if track.ndim == 1:
        track = np.column_stack([track, track])
    return np.column_stack([fftconvolve(track[:, side], echo[:, side])[:len(track)] for side in range(2)])


def soften_ends(sound, rise=0.0005, fade=0.01):
    sound = sound.copy()
    up, down = count(rise), count(fade)
    shape = (lambda ramp: ramp[:, None]) if sound.ndim == 2 else (lambda ramp: ramp)
    sound[:up] *= shape(np.linspace(0.0, 1.0, up))
    sound[-down:] *= shape(np.linspace(1.0, 0.0, down))
    return sound


def as_loud_as(sound, decibels):
    """Makes the loudest moment (50 ms) of a short sound this loud, going by the
    part a small speaker can play, so every take comes out the same."""
    heard = high_pass(sound, 300.0) ** 2
    window = min(count(0.05), len(sound))
    loudest = np.sqrt(np.convolve(heard, np.ones(window) / window, "valid").max())
    sound = sound * level(decibels) / loudest
    return np.tanh(sound / 0.9) * 0.9      # rounds off a stray peak


def save(name, sound, peak_db=-3.0, quality=0.6):
    """Into assets/audio, as loud as `peak_db` allows (None = as it is)."""
    if peak_db is not None:
        sound = sound / np.abs(sound).max() * level(peak_db)
    path = AUDIO / (name + ".ogg")
    # In pieces: writing minutes of Vorbis in one go can overflow the encoder.
    with soundfile.SoundFile(path, "w", RATE, 1 if sound.ndim == 1 else 2, format="OGG",
                             subtype="VORBIS", compression_level=1.0 - quality) as out:
        for start in range(0, len(sound), RATE):
            out.write(sound[start:start + RATE])
    print(f"{path.name:22} {len(sound) / RATE:7.2f} s  {path.stat().st_size / 1024:6.0f} KB")
