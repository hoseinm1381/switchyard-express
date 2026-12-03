"""Reproduce the legacy synthesized effects in a scratch folder for comparison."""

from array import array
from math import exp, pi, sin, tanh
from pathlib import Path
import argparse
import random
import subprocess
import wave


ROOT = Path(__file__).resolve().parent.parent
RATE = 24_000
TAU = 2 * pi


def note(signal, start, length, midi, gain, instrument):
    offset = round(RATE * start)
    frequency = 440 * 2 ** ((midi - 69) / 12)
    for index in range(min(round(length * RATE), len(signal) - offset)):
        time = index / RATE
        phase = TAU * frequency * time
        shape = min(1, time * 44) * min(1, (length - time) * 10)
        if instrument == "bell":
            sample = sin(phase) * exp(-3 * time) + 0.34 * sin(phase * 2.04) * exp(-9 * time)
        elif instrument == "whistle":
            sample = (sin(phase + 0.18 * sin(30 * time)) + 0.21 * sin(2 * phase)) * exp(-2 * time)
        elif instrument == "bass":
            sample = (sin(phase) + 0.16 * sin(2 * phase)) * exp(-3.2 * time)
        else:
            sample = (sin(phase) + 0.22 * sin(3 * phase)) * exp(-1.5 * time)
        signal[offset + index] += shape * sample * gain


def effects():
    recipes = {
        "points": [(0.02, .14, 57, .35, "bass"), (.063, .16, 74, .24, "bell")],
        "bell": [(0.01, .42, 86, .28, "bell")],
        "arrival": [(.01, .45, 77, .24, "whistle"), (.22, .50, 84, .22, "whistle")],
        "freight": [(.02, .62, 55, .30, "whistle"), (.11, .58, 62, .13, "whistle")],
        "distant_whistle": [(.04, .67, 58, .14, "whistle"), (.08, .64, 65, .095, "whistle"),
                            (.38, .71, 58, .058, "whistle"), (.43, .63, 65, .041, "whistle")],
        "pip_whistle": [(.025, .36, 79, .28, "whistle"), (.036, .33, 86, .14, "whistle"),
                        (.27, .49, 83, .23, "whistle"), (.44, .41, 79, .07, "whistle")],
        "wheels": [(.01, .20, 44, .18, "bass"), (.15, .23, 46, .15, "bass"), (.31, .23, 43, .16, "bass")],
        "repair": [(0.02, .26, 66, .2, "bell"), (.14, .32, 73, .26, "bell"), (.28, .34, 78, .22, "bell")],
        "alarm": [(0.01, .46, 65, .32, "whistle"), (.16, .52, 59, .23, "whistle")],
        "clear": [(.02, .8, 72, .23, "bell"), (.14, .78, 76, .26, "bell"), (.28, .79, 79, .25, "bell"), (.48, .70, 84, .28, "bell")],
        "retry": [(.02, .44, 67, .24, "soft"), (.15, .57, 62, .22, "soft")],
        "commendation": [(.01, .53, 74, .19, "bell"), (.17, .61, 81, .20, "bell"), (.32, .55, 86, .14, "bell")],
    }
    rng = random.Random(81)
    for name, pattern in recipes.items():
        signal = [0.0] * round(1.25 * RATE)
        for event in pattern:
            note(signal, *event)
        if name == "points":
            for index in range(800):
                signal[index] += (rng.random() - 0.5) * 0.38 * exp(-index / 225)
        yield name, signal


def ambiences():
    for name in ("yard", "rain"):
        rng = random.Random(165 if name == "rain" else 196)
        period = 8 * RATE
        seam = RATE // 3
        signal = [0.0] * (period + seam)
        slow = fast = 0.0
        for index in range(len(signal)):
            breeze = rng.uniform(-1, 1)
            slow += (breeze - slow) * 0.018
            fast += (breeze - fast) * 0.21
            time = TAU * index / period
            if name == "rain":
                signal[index] = 0.22 * fast + 0.12 * slow * (1 + 0.35 * sin(2 * time))
            else:
                signal[index] = 0.20 * slow * (1 + 0.3 * sin(time))
        if name == "yard":
            for start in (0.8, 1.08, 3.8, 4.11, 6.19, 6.45):
                note(signal, start, 0.15, rng.choice((94, 96, 98)), 0.025, "whistle")
        for index in range(seam):
            blend = index / seam
            signal[index] = signal[period + index] * (1 - blend) + signal[index] * blend
        yield name, signal[:period]


def encode(ffmpeg, group, name, signal):
    scratch = ROOT / ".scratch"
    scratch.mkdir(exist_ok=True)
    target = scratch / "legacy_rail_audio" / group
    target.mkdir(exist_ok=True, parents=True)
    intermediate = scratch / f"score-{name}.wav"
    try:
        with wave.open(str(intermediate), "wb") as stream:
            stream.setparams((1, 2, RATE, len(signal), "NONE", "not compressed"))
            stream.writeframes(array("h", (round(tanh(sample) * 32000) for sample in signal)).tobytes())
        subprocess.run([ffmpeg, "-nostdin", "-v", "error", "-y", "-i", str(intermediate), "-c:a", "libvorbis",
                        "-q:a", "4", str(target / f"{name}.ogg")], check=True)
    finally:
        intermediate.unlink(missing_ok=True)


def signal_watch():
    """An unpitched two-bar rhythm that can sit beneath any regional score."""
    signal = [0.0] * (RATE * 6)
    rng = random.Random(983)
    for start, accent in ((0.16, .32), (.88, .19), (1.65, .22), (2.40, .23),
                          (3.16, .33), (3.86, .19), (4.61, .22), (5.13, .16), (5.39, .24)):
        offset = round(start * RATE)
        smoothed = 0.0
        for index in range(round(.18 * RATE)):
            seconds = index / RATE
            smoothed += (rng.uniform(-1, 1) - smoothed) * .18
            noise = smoothed * .68 + sin(TAU * 59 * seconds) * exp(-45 * seconds) * .32
            signal[offset + index] += noise * accent * 3.2 * min(1, seconds * 400) * exp(-21 * seconds)
    return signal


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--ffmpeg", default="ffmpeg")
    parser.add_argument("--effect", help="Render just one named effect without rebuilding the other assets.")
    parser.add_argument("--dispatch-tension", action="store_true", help="Render the Signal Watch music layer.")
    args = parser.parse_args()
    if args.dispatch_tension:
        encode(args.ffmpeg, "music", "signal_watch", signal_watch())
        raise SystemExit(0)
    count = 0
    for effect, samples in effects():
        if args.effect and args.effect != effect:
            continue
        encode(args.ffmpeg, "sfx", effect, samples)
        count += 1
    if args.effect and count == 0:
        parser.error(f"unknown effect {args.effect}")
    if not args.effect:
        for ambience, samples in ambiences():
            encode(args.ffmpeg, "ambience", ambience, samples)
    print(f"Rendered {count} original railway effect{'s' if count != 1 else ''}"
          + (" and two ambience loops." if not args.effect else "."))
