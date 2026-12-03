"""Render the English cast using the installed Qwen VoiceDesign and Base models."""

import argparse
from collections import defaultdict
import gc
import hashlib
import json
import logging
import os
from pathlib import Path
import re
import shutil
import sys
from tempfile import TemporaryDirectory
import time


ROOT = Path(__file__).resolve().parent.parent
WORKSTATION = Path("F:/aoe_4_temp/ai_voice/tts-workstation")
MODELS = Path("ComfyUI_windows_portable/ComfyUI/models/TTS/qwen3_tts")
SCENE = ROOT / "campaign" / "story.txt"
BEATS = ROOT / "campaign" / "story_beats.txt"
REFERENCES = ROOT / "art_source" / "voice_cast"
SCRATCH = ROOT / ".scratch" / "qwen-voices"
CAST = {
    "W": (
        "Aunt Wren",
        "Settle in, dear. I put the kettle on before the first train arrived. "
        "There is plenty of time to listen before we ring the bell.",
        "A mature woman, warm middle-low register, relaxed and articulate North American English. "
        "Gentle authority, slight husk, a quiet smile and natural pauses. Sound like an experienced aunt talking to one person.",
    ),
    "P": (
        "Pip",
        "I brought the timetable, two pencils, and a sandwich for emergencies. "
        "Apparently the sandwich is already an emergency.",
        "An energetic young adult male with a light high-mid speaking register and a bright open smile. "
        "Playful and quick but clearly articulated North American English, with small lifts and comfortable natural phrasing.",
    ),
    "N": (
        "Nix",
        "Well, it is definitely a machine. It has three spare screws and a button nobody has dared to touch. "
        "I call that promising.",
        "A quick-witted adult woman, clear mid register, a slightly dry forward resonance and playful precision. "
        "Conversational North American English. Give the punch line a small lift, with clean transitions and no exaggeration.",
    ),
    "B": (
        "Bramble",
        "Mind where you put your boots. I checked both bolts before breakfast. "
        "The west gate is sound, and the tea will be ready when we get back.",
        "A friendly middle-aged man with a low chest voice and a little natural grain, sturdy and calm. "
        "Even North American English pace, firm consonants, warm endings, like a careful mechanic speaking beside a workbench.",
    ),
    "S": (
        "Director Slate",
        "The record should show that we arrived on time. Please initial the lower line. "
        "Yes, I did bring a second pen in case the first failed inspection.",
        "A dignified older adult male speaker, mid-low rounded resonance, measured precise Southern English pronunciation. "
        "Formal but human and quietly dry. Distinct pauses after complete thoughts, restrained melodic variation.",
    ),
    "E": (
        "Elio",
        "I kept a light in the window. Nobody asked me to, but I liked the thought that somebody might be looking. "
        "Come in, the kettle is still warm.",
        "An elderly man with a light mid speaking register, an airy and gentle but intelligible timbre. "
        "Plain North American English with slightly longer rests, reassuring and quietly amused, very close and natural.",
    ),
}


def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def settings():
    SCRATCH.mkdir(parents=True, exist_ok=True)
    REFERENCES.mkdir(parents=True, exist_ok=True)
    sys.dont_write_bytecode = True
    logging.logAsyncioTasks = False
    for key, value in {
        "HF_HUB_OFFLINE": "1",
        "TRANSFORMERS_OFFLINE": "1",
        "HF_HOME": str(SCRATCH / "hf"),
        "TORCH_HOME": str(SCRATCH / "torch"),
        "CUDA_CACHE_PATH": str(SCRATCH / "cuda"),
        "NUMBA_CACHE_DIR": str(SCRATCH / "numba"),
        "TORCHINDUCTOR_CACHE_DIR": str(SCRATCH / "torchinductor"),
        "TRITON_CACHE_DIR": str(SCRATCH / "triton"),
    }.items():
        os.environ[key] = value


def source_rows():
    lines = []
    for row in SCENE.read_text(encoding="utf-8-sig").splitlines():
        if not row.strip() or row.startswith("#"):
            continue
        mission, *speech = [section.strip() for section in row.split("|")]
        for index, line in enumerate(speech, 1):
            role, spoken = line.split(" ", 1)
            if role not in CAST:
                raise ValueError(f"Unknown speaker {role} in shift {mission}.")
            lines.append((f"{int(mission):02d}_{index}", role, spoken))
    if len(lines) != 192:
        raise ValueError("The campaign must have 192 baseline narrative cues.")
    for row in BEATS.read_text(encoding="utf-8-sig").splitlines():
        if not row.strip() or row.startswith("#"):
            continue
        mission, index, phase, line = [section.strip() for section in row.split("|")]
        role, spoken = line.split(" ", 1)
        if role not in CAST or phase not in {"intro", "opening", "outro"} or not 1 <= int(mission) <= 48 or int(index) < 5:
            raise ValueError(f"Invalid story beat: {row}")
        lines.append((f"{int(mission):02d}_{int(index)}", role, spoken))
    if len({cue for cue, _, _ in lines}) != len(lines):
        raise ValueError("The campaign narrative cues must have unique IDs.")
    return lines


def normalized(waveform, sample_rate, text):
    import numpy as np

    waveform = np.asarray(waveform, dtype=np.float32).reshape(-1)
    if not np.isfinite(waveform).all() or len(waveform) < sample_rate * 0.35:
        raise ValueError("Empty, short, or invalid voice waveform")
    hop = sample_rate // 100
    rms = float(np.sqrt(np.mean(waveform ** 2)))
    chunks = waveform[: len(waveform) // hop * hop].reshape(-1, hop)
    active = np.flatnonzero(np.sqrt(np.mean(chunks ** 2, axis=1)) > max(0.0025, rms * 0.055))
    if not active.size:
        raise ValueError("No active speech")
    first = max(0, active[0] * hop - sample_rate * 65 // 1000)
    last = min(len(waveform), (active[-1] + 1) * hop + sample_rate * 145 // 1000)
    wave = waveform[first:last].copy()
    duration = len(wave) / sample_rate
    words = len(re.findall(r"[A-Za-z]+(?:'[a-z]+)?", text))
    if not max(0.45, words * 0.15) <= duration <= min(24, words * 0.71 + 2):
        raise ValueError(f"{duration:.2f}s duration for {words} words")
    peak = float(np.max(np.abs(wave)))
    gain = min(0.105 / float(np.sqrt(np.mean(wave ** 2))), 0.92 / peak, 5.0)
    wave *= gain
    ramp = sample_rate * 8 // 1000
    wave[:ramp] *= np.linspace(0, 1, ramp)
    wave[-ramp:] *= np.linspace(1, 0, ramp)
    return wave, duration


def model_for(workstation, family):
    import torch
    from qwen_tts import Qwen3TTSModel

    location = workstation / MODELS / f"Qwen3-TTS-12Hz-1.7B-{family}"
    if not (location / "model.safetensors").is_file():
        raise FileNotFoundError(location)
    return Qwen3TTSModel.from_pretrained(
        str(location), device_map="cuda:0", dtype=torch.bfloat16,
        attn_implementation="sdpa", local_files_only=True,
    )


def design(workstation):
    import soundfile as sf
    import torch

    missing = [role for role in CAST if not (REFERENCES / f"{role}.wav").is_file()]
    if not missing:
        return
    model = model_for(workstation, "VoiceDesign")
    try:
        for role in missing:
            name, text, instruction = CAST[role]
            for take in range(3):
                try:
                    torch.manual_seed(3521 + ord(role) * 37 + take * 173)
                    with torch.inference_mode():
                        waveforms, rate = model.generate_voice_design(
                            text=text, language="English", instruct=instruction,
                            max_new_tokens=280, temperature=0.75, top_p=0.91,
                        )
                    audio, duration = normalized(waveforms[0], rate, text)
                    stage = SCRATCH / f"reference-{role}.wav"
                    try:
                        sf.write(stage, audio, rate, subtype="PCM_16")
                        os.replace(stage, REFERENCES / f"{role}.wav")
                    finally:
                        stage.unlink(missing_ok=True)
                    print(f"CAST {name}: {duration:.2f}s designed reference", flush=True)
                    break
                except ValueError:
                    if take == 2:
                        raise
    finally:
        del model
        gc.collect()
        torch.cuda.empty_cache()


def write_clip(cue, waveform, sample_rate, text):
    import numpy as np
    import soundfile as sf

    clip, duration = normalized(waveform, sample_rate, text)
    target = SCRATCH / f"{cue}.ogg"
    staged = SCRATCH / f"{cue}.part"
    try:
        sf.write(staged, clip, sample_rate, format="OGG", subtype="VORBIS", compression_level=0.65)
        decoded, actual_rate = sf.read(staged)
        if sample_rate != actual_rate or not np.isfinite(decoded).all() or len(decoded) != len(clip):
            raise ValueError("Ogg decode verification failed")
        peak = float(np.max(np.abs(decoded)))
        if peak >= 0.99 or float(np.sqrt(np.mean(decoded ** 2))) < 0.007:
            raise ValueError("Ogg decode would clip or play silently")
        os.replace(staged, target)
    finally:
        staged.unlink(missing_ok=True)
    return {"sha256": sha(target), "seconds": round(duration, 3), "peak": round(peak, 4), "bytes": target.stat().st_size}


def synthesize(workstation, rows, batch_size, pilot, accelerator, retakes):
    import torch

    design(workstation)
    if accelerator:
        sys.path.insert(0, str(accelerator.resolve(strict=True)))
        from faster_qwen3_tts import FasterQwen3TTS

        model = FasterQwen3TTS.from_pretrained(
            str(workstation / MODELS / "Qwen3-TTS-12Hz-1.7B-Base"),
            device="cuda:0", dtype=torch.bfloat16, max_seq_len=512,
            local_files_only=True,
        )
    else:
        model = model_for(workstation, "Base")
    manifest = SCRATCH / "generated.json"
    receipts = json.loads(manifest.read_text(encoding="utf-8")) if manifest.exists() else {}
    unknown = set(retakes) - {cue for cue, _, _ in rows}
    if unknown:
        raise ValueError(f"Unknown retake IDs: {', '.join(sorted(unknown))}")
    grouped = defaultdict(list)
    for cue, role, text in rows:
        fingerprint = hashlib.sha256((role + text + sha(REFERENCES / f"{role}.wav")).encode()).hexdigest()
        old = receipts.get(cue, {})
        target = SCRATCH / f"{cue}.ogg"
        if cue not in retakes and target.is_file() and old.get("request") == fingerprint and old.get("sha256") == sha(target):
            continue
        if not pilot or not grouped[role]:
            grouped[role].append((cue, text, fingerprint))
    for role, cues in grouped.items():
        reference_model = model.model if accelerator else model
        prompt = reference_model.create_voice_clone_prompt(
            ref_audio=str(REFERENCES / f"{role}.wav"), ref_text=CAST[role][1], x_vector_only_mode=False,
        )
        def generate(texts, budget, temperature):
            with torch.inference_mode():
                return model.generate_voice_clone(
                    text=texts[0] if accelerator else texts,
                    language="English" if accelerator else ["English"] * len(texts),
                    voice_clone_prompt=prompt, max_new_tokens=budget, temperature=temperature, top_p=0.92,
                    **({"ref_text": CAST[role][1]} if accelerator else {}),
                )

        cues.sort(key=lambda cue: (len(cue[1]), cue[0]))
        current = 0
        while current < len(cues):
            batch = cues[current:current + batch_size]
            texts = [entry[1] for entry in batch]
            token_budget = min(245, max(110, 49 + 6 * max(len(text.split()) for text in texts)))
            stamp = time.monotonic()
            cue = batch[0][0]
            seed = 44001 + sum(ord(char) for char in cue) * 241 + ord(role) * 37
            take = int(receipts.get(cue, {}).get("take", 0)) + int(cue in retakes)
            seed += take * 321431
            torch.manual_seed(seed)
            try:
                waves, rate = generate(texts, token_budget, 0.69)
            except torch.cuda.OutOfMemoryError:
                torch.cuda.empty_cache()
                if batch_size == 1:
                    raise
                batch_size = max(1, batch_size // 2)
                continue
            if len(waves) != len(batch):
                raise ValueError("The voice engine returned the wrong number of clips.")
            for (cue, text, fingerprint), raw in zip(batch, waves):
                for attempt in range(4):
                    try:
                        receipt = write_clip(cue, raw, rate, text)
                        break
                    except ValueError as issue:
                        if attempt == 3:
                            raise RuntimeError(f"{cue}: {issue}") from issue
                        torch.manual_seed(seed + (attempt + 1) * 104729)
                        retry, rate = generate([text], 288, 0.74)
                        raw = retry[0]
                receipts[cue] = {"speaker": role, "request": fingerprint,
                                 "runtime": "qwen-cuda-graph" if accelerator else "qwen-tts", "take": take, **receipt}
            current += len(batch)
            next_manifest = SCRATCH / "generated.pending.json"
            next_manifest.write_text(json.dumps(receipts, indent=2) + "\n", encoding="utf-8")
            os.replace(next_manifest, manifest)
            print(f"VOICE {len(receipts):3d}/{len(rows)} {CAST[role][0]:15s} batch {len(batch):2d} in {time.monotonic() - stamp:.1f}s", flush=True)
    if not pilot:
        if set(receipts) != {cue for cue, _, _ in rows}:
            raise ValueError("The generated bank is incomplete.")
        print("QWEN_BANK_READY", len(receipts), "decoded clips", flush=True)


def install():
    rows = source_rows()
    planned = {cue for cue, _, _ in rows}
    manifest_path = SCRATCH / "generated.json"
    records = json.loads(manifest_path.read_text(encoding="utf-8"))
    if set(records) != planned:
        raise ValueError("Finish producing the new voice bank before installing it.")
    for cue, role, text in rows:
        fingerprint = hashlib.sha256((role + text + sha(REFERENCES / f"{role}.wav")).encode()).hexdigest()
        if records[cue]["request"] != fingerprint or records[cue]["sha256"] != sha(SCRATCH / f"{cue}.ogg"):
            raise ValueError(f"Generation receipt does not match {cue}.")
    destination = ROOT / "audio" / "voice" / "en"
    destination.mkdir(parents=True, exist_ok=True)
    changed = []
    with TemporaryDirectory(prefix="rollback-", dir=SCRATCH) as temporary:
        backup = Path(temporary)
        try:
            for cue in sorted(planned):
                target = destination / f"{cue}.ogg"
                if target.is_file() and sha(target) == records[cue]["sha256"]:
                    continue
                if target.exists():
                    shutil.copy2(target, backup / target.name)
                candidate = backup / f"{cue}.candidate"
                shutil.copy2(SCRATCH / target.name, candidate)
                os.replace(candidate, target)
                changed.append(target)
        except OSError:
            for target in reversed(changed):
                original = backup / target.name
                if original.is_file():
                    os.replace(original, target)
                else:
                    target.unlink()
            raise
    shutil.copy2(manifest_path, REFERENCES / "generation_receipts.json")
    duration = sum(entry["seconds"] for entry in records.values())
    peak = max(entry["peak"] for entry in records.values())
    print(f"QWEN_BANK_INSTALLED {len(records)} clips · {duration:.1f}s total · {peak:.3f} maximum decoded peak")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workstation", type=Path, default=WORKSTATION)
    parser.add_argument("--batch-size", type=int, default=2)
    parser.add_argument("--accelerator", type=Path, help="Optional compatible faster_qwen3_tts package parent.")
    parser.add_argument("--retake", nargs="+", default=[], metavar="CUE", help="Render new takes for specified IDs.")
    parser.add_argument("--pilot", action="store_true")
    parser.add_argument("--install", action="store_true")
    args = parser.parse_args()
    if not 1 <= args.batch_size <= 16:
        parser.error("Use a batch size between 1 and 16.")
    settings()
    import msvcrt

    with (SCRATCH / "generation.lock").open("a+b") as lock:
        lock.seek(0)
        msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        if args.install:
            install()
        else:
            import torch

            torch.set_num_threads(4)
            if not torch.cuda.is_available():
                raise RuntimeError("The qualified Qwen workstation needs CUDA.")
            torch.cuda.set_per_process_memory_fraction(0.83)
            synthesize(args.workstation, source_rows(), 1 if args.accelerator or args.retake else args.batch_size,
                       args.pilot, args.accelerator, args.retake)
