"""Screen Qwen campaign takes against the script with the workstation's offline Whisper model."""

from argparse import ArgumentParser
from collections import defaultdict
from difflib import SequenceMatcher
from math import gcd
from pathlib import Path
import os
import re
import sys


ROOT = Path(__file__).resolve().parent.parent
STATION = Path("F:/aoe_4_temp/ai_voice/tts-workstation")


def tokens(sentence):
    return re.findall(r"[a-z0-9]+(?:'[a-z]+)?", sentence.lower().replace("’", "'"))


def check(args):
    sys.path.insert(0, str(ROOT / "art_source"))
    sys.path.insert(0, str(args.workstation / "validation-packages"))
    os.environ["NUMBA_CACHE_DIR"] = str(ROOT / ".scratch" / "voice-validation-numba")
    import soundfile as sf
    import torch
    import whisper
    from scipy.signal import resample_poly
    from render_qwen_dialogue import source_rows

    torch.set_num_threads(2)
    torch.set_num_interop_threads(1)
    model = whisper.load_model(str(args.workstation / "models" / "whisper" / "base.pt"), device=args.device)
    inputs = defaultdict(list)
    for cue, role, text in source_rows():
        if args.cues and cue not in args.cues:
            continue
        path = args.bank / f"{cue}.ogg"
        if path.is_file():
            inputs[role].append((cue, text, path))
    chosen = [sample for group in inputs.values() for sample in (group if args.all or args.cues else [group[0], group[-1]])]
    if args.cues and set(args.cues) != {sample[0] for sample in chosen}:
        raise ValueError("A requested dialogue cue is unknown or has no audio.")
    scores = []
    low_confidence = []
    for cue, expected, path in dict((sample[0], sample) for sample in chosen).values():
        audio, rate = sf.read(path, dtype="float32")
        divisor = gcd(rate, 16000)
        samples = resample_poly(audio, 16000 // divisor, rate // divisor)
        feature = whisper.log_mel_spectrogram(whisper.pad_or_trim(samples), n_mels=model.dims.n_mels).to(args.device)
        with torch.inference_mode():
            result = whisper.decode(model, feature, whisper.DecodingOptions(
                language="en", fp16=args.device == "cuda", sample_len=70, temperature=0.0,
                prompt="Aunt Wren, Pip, Nix, Bramble, Slate, Elio, Whistlewood, Bellflower, Fogbrook, Frostpeak, Brassbell, Heartline.",
            ))
        score = SequenceMatcher(a=tokens(expected), b=tokens(result.text), autojunk=False).ratio()
        scores.append(score)
        if score < 0.73:
            low_confidence.append(cue)
            print(f"REVIEW {cue} ({score:.2f}) «{result.text}»", flush=True)
        else:
            print(f"SPEECH {cue} {score:.2f}", flush=True)
    if not scores:
        raise RuntimeError("No voice files to screen.")
    print(f"SPEECH_SCREEN {len(scores)} takes; mean token agreement {sum(scores) / len(scores):.3f}; "
          f"{len(low_confidence)} flagged.", flush=True)


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--workstation", type=Path, default=STATION)
    parser.add_argument("--bank", type=Path, default=ROOT / ".scratch" / "qwen-voices")
    parser.add_argument("--device", choices=["cpu", "cuda"], default="cpu")
    parser.add_argument("--all", action="store_true")
    parser.add_argument("--cues", nargs="+", metavar="CUE", help="Screen specified dialogue IDs.")
    check(parser.parse_args())
