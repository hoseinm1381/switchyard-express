"""Publish the standalone Windows build and a verified Web ZIP with release digests."""

from argparse import ArgumentParser
from hashlib import sha256
from tempfile import NamedTemporaryFile
from pathlib import Path
import re
from shutil import copyfile
from zipfile import ZIP_DEFLATED, ZipFile


ROOT = Path(__file__).resolve().parents[1]
WINDOWS_EXE = "SwitchyardExpress.exe"
WEB_FILES = ("index.html", "index.js", "index.wasm", "index.pck", "index.png",
            "index.icon.png", "index.apple-touch-icon.png", "index.audio.worklet.js",
            "index.audio.position.worklet.js")


def project_version():
    text = (ROOT / "project.godot").read_text(encoding="utf-8")
    match = re.search(r'config/version="([^"]+)"', text)
    if not match:
        raise ValueError("Could not read config/version from project.godot.")
    return match.group(1)


def bundle_web(path, folder):
    files = {member: folder / member for member in WEB_FILES}
    for source in files.values():
        if not source.is_file() or source.stat().st_size == 0:
            raise ValueError(f"Missing or empty export file: {source}")
    files["LICENSES.md"] = ROOT / "LICENSES.md"
    files["ASSET_LICENSE_MANIFEST.csv"] = ROOT / "ASSET_LICENSE_MANIFEST.csv"
    files.update({f"licenses/{file.name}": file for file in sorted((ROOT / "licenses").glob("*.txt"))})
    with NamedTemporaryFile(dir=path.parent, suffix=".tmp", delete=False) as handle:
        staged = Path(handle.name)
    try:
        with ZipFile(staged, "w", ZIP_DEFLATED, compresslevel=6) as archive:
            for destination, source in sorted(files.items()):
                archive.write(source, destination)
        with ZipFile(staged) as archive:
            if set(archive.namelist()) != files.keys():
                raise ValueError(f"Archive verification failed for {path.name}.")
            for member, original in files.items():
                with archive.open(member) as packaged, original.open("rb") as source:
                    if file_digest(packaged) != file_digest(source):
                        raise ValueError(f"Packaged file differs from source: {member}")
        staged.replace(path)
    finally:
        staged.unlink(missing_ok=True)
    print(f"{path.name}: {len(files)} entries, {path.stat().st_size:,} bytes, all payload hashes verified")


def file_digest(stream):
    digest = sha256()
    while chunk := stream.read(1024 * 1024):
        digest.update(chunk)
    return digest.hexdigest()


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, default=ROOT / "release")
    parser.add_argument("--windows-exe", type=Path)
    parser.add_argument("--web-directory", type=Path, default=ROOT / ".scratch/web")
    args = parser.parse_args()
    release = args.directory.resolve()
    windows = release / WINDOWS_EXE
    source = (args.windows_exe or windows).resolve()
    if not source.is_file() or source.stat().st_size == 0:
        raise ValueError(f"Missing or empty export file: {source}")
    release.mkdir(parents=True, exist_ok=True)
    web = release / f"SwitchyardExpress-{project_version()}-web.zip"
    bundle_web(web, args.web_directory)
    if source != windows:
        with NamedTemporaryFile(dir=release, suffix=".tmp", delete=False) as handle:
            staged = Path(handle.name)
        try:
            copyfile(source, staged)
            staged.replace(windows)
        finally:
            staged.unlink(missing_ok=True)
    with (release / "SHA256SUMS.txt").open("w", encoding="utf-8", newline="\n") as manifest:
        for file in (windows, web):
            with file.open("rb") as stream:
                manifest.write(f"{file_digest(stream)}  {file.name}\n")


if __name__ == "__main__":
    main()
