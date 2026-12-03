"""Import Abstraction’s openly licensed soundtrack loops and balance them in Ogg."""

import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory


ROOT = Path(__file__).resolve().parent.parent
MUSIC = ROOT / "audio" / "music"


def convert(entry, destination, ffmpeg):
    slot, title, artist, _, media_url, source_sha, lufs = entry
    target = destination / f"{slot}.ogg"
    source = destination / f"source-{slot}.ogg"
    subprocess.run([
        "curl.exe", "--fail", "--location", "--silent", "--show-error",
        "--retry", "2", "--connect-timeout", "12", "--max-time", "180",
        "--output", str(source), media_url,
    ], check=True)
    try:
        with source.open("rb") as stream:
            if hashlib.file_digest(stream, "sha256").hexdigest() != source_sha:
                raise ValueError(f"The downloaded bytes do not match the catalog for {title}.")
        gain = max(-15.0, min(3.0, -22.0 - float(lufs)))
        subprocess.run([
            ffmpeg, "-nostdin", "-v", "error", "-y", "-i", str(source),
            "-vn", "-map_metadata", "-1", "-af", f"asetpts=N/SR/TB,volume={gain:.2f}dB", "-ac", "2",
            "-c:a", "libvorbis", "-q:a", "3", "-metadata", f"title={title}",
            "-metadata", f"artist={artist}", "-metadata", "license=https://creativecommons.org/publicdomain/zero/1.0/",
            str(target),
        ], check=True)
        subprocess.run([
            ffmpeg, "-nostdin", "-v", "error", "-xerror", "-i", str(target),
            "-af", "asetpts=N/SR/TB", "-f", "null", "-",
        ], check=True)
        if target.stat().st_size < 50000:
            raise ValueError(f"The decoded mix appears to be too small for {title}.")
        print(f"MUSIC {slot:7s} {title:18s} {target.stat().st_size:,} bytes", flush=True)
    finally:
        source.unlink(missing_ok=True)
    return target


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ffmpeg", default="ffmpeg")
    config = parser.parse_args()
    rows = [line.split("\t") for line in (MUSIC / "catalog.tsv").read_text(encoding="utf8").splitlines() if line]
    if len(rows) != 9 or len({row[0] for row in rows}) != len(rows):
        raise ValueError("Expected nine distinct soundtrack slots.")
    scratch = ROOT / ".scratch"
    scratch.mkdir(exist_ok=True)
    with TemporaryDirectory(prefix="soundtrack-", dir=scratch) as work:
        directory = Path(work)
        with ThreadPoolExecutor(max_workers=3) as workers:
            futures = [workers.submit(convert, row, directory, config.ffmpeg) for row in rows]
            results = [future.result() for future in futures]
        for cue in results:
            cue.replace(MUSIC / cue.name)
    print("SOUNDTRACK_READY nine decoded CC0 cues")
