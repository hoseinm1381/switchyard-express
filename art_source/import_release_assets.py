"""Install the sourced interface icons, railway recordings and alerts used by 0.2."""

import argparse
from array import array
import base64
from hashlib import sha256, sha512
from pathlib import Path
import re
import subprocess
import tarfile
import tempfile
from urllib.request import Request, urlopen
import wave
import zipfile


ROOT = Path(__file__).resolve().parents[1]
LUCIDE = "https://registry.npmjs.org/lucide-static/-/lucide-static-0.468.0.tgz"
LUCIDE_INTEGRITY = "JvpWui2umxRyEVMoETfMzb+qKqibV/sdoqJbKmW1JLdkuhXluJKoO6NqCbvCK/vAbUuH5bTEFD4T6uECsrNcnA=="
COMMONS = "https://upload.wikimedia.org/wikipedia/commons/"
SOURCES = {
    "kenney-oga.zip": ("https://opengameart.org/sites/default/files/kenney_interfaceSounds.zip",
                       "f2193d072726d6758a5f7871b2dcc54dcce0d5c35c6f0a62f92549b327c81232"),
    "jingles.zip": ("https://opengameart.org/sites/default/files/jingleSounds_Kenney.zip",
                    "be324b6cf26e35c95c2a344569a2470512819d0246cc81328bef3499de3682e5"),
    "whistle.ogg": (COMMONS + "5/51/WWS_SteamWhistle.ogg", "ae2c46cabb7c3050d56676d7d9d42a2be1f5ae9da3f636bacb08cb7235d7fb1f"),
    "steam.ogg": (COMMONS + "6/6c/Steam_engine.ogg", "9c1b2e0963f6bc208f8455eda48ac265bed8e48491b4f873f38a44432a65afc4"),
    "birds.ogg": (COMMONS + "3/38/Birds_forest.ogg", "60d77abf548030e85abec22053a6392df91320718e26b93180f562b1bf7989ac"),
    "rain.ogg": (COMMONS + "0/0e/Rain_%281%29.ogg", "31efcbe952a3989a9276774e2d7be61a2dc98fdd785a94d1435fc19cda9a84d1"),
    "school-bell.ogg": (COMMONS + "1/13/Old_school_bell_4.ogg", "cf683fc3c6ab9a772a47e117fb69d75ffcf02a4c65dd5c642a0f1bee398c1e42"),
}
ICONS = ("train-front", "route", "infinity", "warehouse", "tag", "award", "book-open", "sliders-horizontal", "lock", "star")


def acquire(path, url, match):
    if not path.exists():
        request = Request(url, headers={"User-Agent": "SwitchyardExpress/0.2 asset reproducibility"})
        with urlopen(request, timeout=24) as response:
            path.write_bytes(response.read(16 * 1024 * 1024))
    if not match(path.read_bytes()):
        raise ValueError(f"Upstream digest mismatch for {path.name}.")


def icons(archive):
    target = ROOT / "art/ui"
    target.mkdir(exist_ok=True)
    with tarfile.open(archive) as upstream:
        for name in ICONS:
            image = upstream.extractfile(f"package/icons/{name}.svg").read().decode()
            image = image.replace('width="24"', 'width="72"').replace('height="24"', 'height="72"')
            image = image.replace('stroke="currentColor"', 'stroke="#ffffff"')
            (target / f"{name}.svg").write_text(image, encoding="utf-8")
            if name == "star":
                (target / "star-filled.svg").write_text(image.replace('fill="none"', 'fill="#ffffff"'), encoding="utf-8")
        notice = upstream.extractfile("package/LICENSE").read()
        (ROOT / "licenses/lucide.txt").write_bytes(notice)
    train = (target / "train-front.svg").read_text(encoding="utf-8")
    paths = train[train.index("<path"):train.index("</svg>")].strip()
    sign = f'''<!-- Train glyph from lucide-static v0.468.0, ISC. See licenses/lucide.txt. -->
<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">
  <rect x="6" y="6" width="244" height="244" rx="53" fill="#142a2a"/>
  <rect x="15" y="15" width="226" height="226" rx="46" fill="none" stroke="#b98b58" stroke-width="5"/>
  <circle cx="128" cy="128" r="86" fill="#253e39" stroke="#e9b573" stroke-width="4"/>
  <g transform="translate(57 57) scale(5.92)" fill="none" stroke="#ffe6b9" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">
    {paths}
  </g>
</svg>
'''
    (ROOT / "art/railway_mark.svg").write_text(sign, encoding="utf-8")


def encode(ffmpeg, source, output, filters, target_peak, channels):
    command = [ffmpeg, "-nostdin", "-hide_banner", "-i", str(source)]
    meter = subprocess.run(command + ["-af", filters + ",volumedetect", "-f", "null", "-"],
                           capture_output=True, text=True, check=True)
    measured = re.search(r"max_volume: (-?\d+(?:\.\d+)?) dB", meter.stderr)
    if measured is None:
        raise ValueError(f"No audio peak measured in {source.name}.")
    gain = target_peak - float(measured.group(1))
    if gain > 30:
        raise ValueError(f"The selected excerpt in {source.name} is too quiet.")
    subprocess.run(command + ["-v", "error", "-y", "-af", filters + f",volume={gain:.2f}dB", "-map_metadata", "-1",
                              "-ar", "44100", "-ac", str(channels), "-c:a", "libvorbis", "-q:a", "4", str(output)], check=True)


def loop_recording(ffmpeg, source, output, seconds, channels, highpass):
    rate = 44100
    raw = subprocess.run([ffmpeg, "-nostdin", "-v", "error", "-ss", "0.6", "-i", str(source),
                          "-t", str(seconds), "-af", f"highpass=f={highpass}", "-ac", str(channels),
                          "-ar", str(rate), "-f", "s16le", "-"], capture_output=True, check=True)
    samples = array("h", raw.stdout)
    overlap = rate * channels
    end = len(samples) - overlap
    if end <= overlap:
        raise ValueError(f"The loop excerpt in {source.name} is too short.")
    for index in range(overlap):
        weight = (index // channels) / rate
        samples[index] = round(samples[index + end] * (1.0 - weight) + samples[index] * weight)
    with wave.open(str(output), "wb") as wav:
        wav.setparams((channels, 2, rate, end // channels, "NONE", "not compressed"))
        wav.writeframes(samples[:end].tobytes())


def sounds(ffmpeg, cache, staging):
    effects = {
        "points": ("kenney-oga.zip", "Audio/switch_001.ogg", -13),
        "menu_move": ("kenney-oga.zip", "Audio/select_002.ogg", -16),
        "repair": ("kenney-oga.zip", "Audio/confirmation_003.ogg", -15),
        "alarm": ("kenney-oga.zip", "Audio/error_008.ogg", -12),
        "retry": ("kenney-oga.zip", "Audio/error_002.ogg", -15),
        "clear": ("jingles.zip", "OGG/jingles_PIZZA/jingles_PIZZA03.ogg", -13),
        "commendation": ("jingles.zip", "OGG/jingles_STEEL/jingles_STEEL01.ogg", -13),
    }
    for key, (archive, member, peak) in effects.items():
        intermediate = staging / ("source-" + key + ".ogg")
        with zipfile.ZipFile(cache / archive) as pack:
            intermediate.write_bytes(pack.read(member))
        encode(ffmpeg, intermediate, staging / f"{key}.ogg", "highpass=f=70", peak, 1)
    railway = {
        "bell": ("school-bell.ogg", 1.39, 0.40, -15, "highpass=f=180"),
        "pip_whistle": ("whistle.ogg", 0.59, 1.21, -11, "highpass=f=170"),
        "distant_whistle": ("whistle.ogg", 4.76, 1.83, -23, "lowpass=f=1300"),
        "arrival": ("whistle.ogg", 1.39, 0.72, -17, "highpass=f=190"),
        "freight": ("steam.ogg", 14.1, 0.95, -16, "lowpass=f=1900"),
        "wheels": ("steam.ogg", 19.9, 1.31, -19, "highpass=f=110"),
    }
    for key, (origin, start, length, peak, equalizer) in railway.items():
        edge = f"afade=t=in:d=0.025,afade=t=out:st={length - 0.13:.3f}:d=0.13"
        filters = f"atrim=start={start}:duration={length},asetpts=PTS-STARTPTS,{equalizer},{edge}"
        encode(ffmpeg, cache / origin, staging / f"{key}.ogg", filters, peak, 1)
    for key, origin, raw_seconds, peak, channels, highpass in [
        ("yard", "birds.ogg", 13, -23, 2, 160), ("rain", "rain.ogg", 30, -17, 1, 90),
    ]:
        # Crossfade the tail into the head, leaving the new end adjacent to the new start.
        intermediate = staging / f"loop-{key}.wav"
        loop_recording(ffmpeg, cache / origin, intermediate, raw_seconds, channels, highpass)
        encode(ffmpeg, intermediate, staging / f"{key}.ogg", "anull", peak, channels)
    for file in list(effects) + list(railway) + ["yard", "rain"]:
        group = "ambience" if file in ["yard", "rain"] else "sfx"
        (ROOT / f"audio/{group}/{file}.ogg").write_bytes((staging / f"{file}.ogg").read_bytes())
    for source, member, notice in [("kenney-oga.zip", "License.txt", "kenney-interface.txt"),
                                   ("jingles.zip", "license.txt", "kenney-jingles.txt")]:
        with zipfile.ZipFile(cache / source) as pack:
            (ROOT / f"licenses/{notice}").write_bytes(pack.read(member))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ffmpeg", default="ffmpeg")
    parser.add_argument("--cache", type=Path, default=ROOT / ".scratch/store-source-audio")
    args = parser.parse_args()
    args.cache.mkdir(exist_ok=True, parents=True)
    for name, (url, digest) in SOURCES.items():
        acquire(args.cache / name, url, lambda data: sha256(data).hexdigest() == digest)
    acquire(args.cache / "lucide.tgz", LUCIDE, lambda data: base64.b64encode(sha512(data).digest()).decode() == LUCIDE_INTEGRITY)
    icons(args.cache / "lucide.tgz")
    with tempfile.TemporaryDirectory(dir=args.cache) as temporary:
        sounds(args.ffmpeg, args.cache, Path(temporary))
    print("Installed 10 Lucide icons, seven interface sounds, six railway cues and two recorded ambience loops.")


if __name__ == "__main__":
    main()
