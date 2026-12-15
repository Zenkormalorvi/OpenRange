"""Render the original 16-bar menu loop. Run with NumPy and ffmpeg installed."""
from pathlib import Path
import subprocess
import numpy as np

rate = 24000
beat = .75
bars = 16
song = np.zeros(int(rate * beat * 4 * bars))
rng = np.random.default_rng(71)


def note(start, length, key, gain, voice="pick"):
    t = np.arange(int(length * rate * beat)) / rate
    w = 2 * np.pi * 440 * 2 ** ((key-69) / 12)
    if voice == "reed":
        p = w * t + .09 * np.sin(t * 29) - .84 * (1 - np.exp(-t * 38))
        v = np.sin(p) + .09 * np.sin(p * 2) + .16 * np.sin(p * 3)
        v *= (1 - np.exp(-t*12)) * np.exp(-t*.65)
    elif voice == "bass":
        v = np.sin(t*w) + .4*np.sin(t*w*2) + .12*np.sin(t*w*3)
        v *= (1 - np.exp(-t*80)) * np.exp(-t*3)
    else:
        v = np.zeros_like(t)
        for h, a in enumerate([1, .55, .34, .14, .09, .04], 1):
            v += a * np.sin(h * w * t * (1+h*h*.000013)) * np.exp(-t*(2.4 + h*.9))
        v *= 1 - np.exp(-t*370)
        v += rng.normal(0,.06,len(t)) * np.exp(-t*100)
    v *= np.minimum(1,(t[-1]-t)*12)
    start = round(start*beat*rate)
    song[(np.arange(len(v))+start) % len(song)] += gain*v


# Open fifths, alternating bass and a quiet answer on the second pass.
chords = {
    "D": (38, 50, 57, 62, 66), "G": (43, 50, 55, 59, 62),
    "B": (35, 50, 54, 59, 62), "A": (33, 52, 57, 61, 64),
}
for i, key in enumerate("DDGDBGAADGBAGADD"):
    base = i*4
    chord = chords[key]
    note(base, 2, chord[0], .31, "bass")
    note(base + 2, 1.5, chord[0]+7, .19, "bass")
    shape = [1, 2, 4, 3, 2, 3, 4, 2] if i % 2 == 0 else [1, 3, 2, 4, 3, 2, 3, 2]
    for n, j in enumerate(shape):
        if n == 7 and i % 4 == 3:
            continue
        note(base + n/2 + (n % 2)*.046, 1.8, chord[j], .15 if n%2 else .2)

melody = [
    (1, 1.5, 69), (2.6, .5, 71), (3, 2.5, 74), (6, 1, 66), (7.5, .45, 69),
    (8, 1.8, 71), (10, 1.5, 67), (12, 2.5, 66),
    (16, 1.5, 62), (17.6, .5, 64), (18, 1.8, 66), (20, 2.5, 67),
    (22.5, .5, 66), (23, 1.8, 64), (26, 1, 61), (27, 2.2, 57),
    (32.5, .5, 66), (33, 1.6, 69), (34.6, .4, 71), (35, 1.6, 74),
    (37, 2.5, 76), (39.5, .5, 74), (40, 2.5, 71), (43, .8, 66), (44, 2, 69),
    (48, 1.5, 67), (49.6, .5, 69), (50, 1.8, 71), (52, 2, 69),
    (54, .9, 64), (55, .85, 61), (56, 3.5, 62),
]
for start, length, key in melody:
    note(start, length, key, .17, "reed")
for delay, gain in [(0.057,.14),(.16,.11),(.32,.08),(.49,.045)]:
    song += np.roll(song, int(delay*rate))*gain
song *= .80 / np.max(np.abs(song))
path = Path(__file__).resolve().parents[1] / "src/music/trail.ogg"
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(rate), "-ac", "1",
                "-i", "-", "-c:a", "libvorbis", "-q:a", "4", str(path)],
               input=song.astype("<f4").tobytes(), check=True)
