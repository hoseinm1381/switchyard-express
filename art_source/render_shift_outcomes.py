"""Synthesize original railway orchestral stingers without intermediate assets."""
from array import array
from math import exp, pi, sin, tanh
from pathlib import Path
import random
import subprocess


RATE = 32000
TAU = 2 * pi
ROOT = Path(__file__).resolve().parents[1] / "audio" / "outcomes"

# Each motif arrives with its own rhythm and orchestration.
MOTIFS = {
    "win_1": (2.38, [(0, 67, .35), (.23, 72, .46), (.49, 76, .58), (.78, 79, .91)], "bell", "chuff"),
    "win_2": (2.83, [(0, 64, .30), (.16, 69, .34), (.34, 72, .51), (.59, 76, .45), (.91, 81, 1.13)], "horn", "chuff"),
    "win_3": (3.45, [(0, 60, .29), (.13, 67, .32), (.31, 72, .42), (.55, 76, .50), (.81, 79, .51),
                    (1.13, 84, 1.55)], "horn", "celebrate"),
    "wrong_station": (2.52, [(0, 72, .42), (.29, 74, .34), (.73, 66, .43), (1.02, 61, 1.0)], "reed", "chuff"),
    "deadline": (2.74, [(0, 86, .24), (.30, 86, .24), (.61, 83, .33), (.96, 79, .32),
                       (1.19, 64, .97)], "bell", "ticks"),
    "collision": (2.79, [(0, 44, .78), (.33, 41, .88), (.73, 48, 1.21)], "horn", "crash"),
    "duck_collision": (2.83, [(0, 78, .29), (.27, 75, .31), (.54, 68, .65), (1.02, 60, 1.23)], "reed", "rustle"),
    "runaway": (2.84, [(0, 57, .73), (.30, 54, .75), (.61, 51, .54), (1.03, 45, 1.23)], "horn", "skid"),
    "dead_end": (2.55, [(0, 57, .39), (.41, 53, .38), (.70, 48, 1.08)], "reed", "buffer"),
}


def voice(t, phase, flavor):
    if flavor == "bell":
        return sin(phase) + .32 * sin(phase * 2.71) * exp(-5 * t)
    if flavor == "reed":
        return sin(phase) + .29 * sin(phase * 3) + .11 * sin(phase * 5)
    return sin(phase) + .25 * sin(phase * 2) + .17 * sin(phase * 3) + .06 * sin(phase * 5)


def note(track, start, pitch, length, flavor, gain, pan=0.0):
    frequency = 440 * 2 ** ((pitch - 69) / 12)
    for i in range(round(length * RATE)):
        t = i / RATE
        phase = TAU * frequency * t + .26 * sin(34 * t) * min(1, 6 * t)
        envelope = min(1, t * (100 if flavor == "bell" else 36)) * min(1, (length - t) * 8)
        drift = exp(-t * (2.9 if flavor == "bell" else .78))
        sample = gain * voice(t, phase, flavor) * envelope * drift
        position = round(start * RATE) + i
        track[position][0] += sample * (.83 - pan)
        track[position][1] += sample * (.83 + pan)


def percussion(track, texture, seed):
    patterns = {
        "chuff": [(0, .19, .41, 98), (.49, .22, .29, 75)],
        "celebrate": [(0, .32, .57, 94), (.58, .24, .48, 112), (1.13, .62, .73, 132)],
        "ticks": [(i * .19, .072, .28 + i * .02, 210) for i in range(7)],
        "crash": [(0, .68, 1.05, 62), (.13, .31, .55, 91), (.36, .57, .36, 58)],
        "rustle": [(0, .29, .62, 125), (.075, .15, .39, 126), (.21, .26, .26, 93)],
        "skid": [(0, .90, .65, 190), (.23, .86, .37, 144), (.98, .31, .61, 64)],
        "buffer": [(0, .32, .93, 65), (.25, .26, .45, 48)],
    }
    rng = random.Random(seed)
    for start, length, gain, root in patterns[texture]:
        smoothed = 0.0
        for i in range(round(length * RATE)):
            t = i / RATE
            smoothed += (rng.uniform(-1, 1) - smoothed) * .16
            weight = exp(-4.6 * t / length) * min(1, 200 * t)
            drum = sin(TAU * root * t * (1 - .23 * t)) * exp(-11 * t)
            sample = gain * weight * (.7 * smoothed + .42 * drum)
            position = round(start * RATE) + i
            track[position][0] += sample * .86
            track[position][1] += sample * .77


def render(key, profile):
    duration, melody, flavor, texture = profile
    track = [[0.0, 0.0] for _ in range(round(RATE * duration))]
    percussion(track, texture, sum(map(ord, key)))
    for index, (start, pitch, length) in enumerate(melody):
        note(track, start, pitch, length, flavor, .43, .12 * (-1) ** index)
        note(track, start + .04, pitch - 12, length, "horn", .20, -.17)
        if index == len(melody) - 1:
            interval = 4 if key.startswith("win") else 3
            note(track, start + .07, pitch - 12 + interval, length, "reed", .16, .19)
            if key == "win_3":
                note(track, start + .08, pitch + 7, length, "bell", .25, -.20)
                note(track, start + .10, pitch - 24, length, "horn", .31)
    samples = [tanh(channel) for frame in track for channel in frame]
    gain = .595 / max(map(abs, samples))
    return array("h", (round(32767 * sample * gain) for sample in samples)).tobytes()


if __name__ == "__main__":
    ROOT.mkdir(exist_ok=True)
    for name, profile in MOTIFS.items():
        subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-y", "-f", "s16le", "-ar", str(RATE),
                        "-ac", "2", "-i", "pipe:0", "-c:a", "libvorbis", "-q:a", "5",
                        str(ROOT / f"{name}.ogg")], input=render(name, profile), check=True)
