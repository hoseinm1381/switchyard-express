"""Check locale message IDs and format fields, or print a translation template."""

from argparse import ArgumentParser
from collections import Counter
from pathlib import Path
import re
import sys
from math import isfinite


ROOT = Path(__file__).resolve().parent.parent
LOCALES = ROOT / "localization"
CONTENT = ROOT / "campaign"
STATION = re.compile(r"(?:^|\s)([A-Z]):")
PLACEHOLDER = re.compile(r"%(?:\d+)?(?:\.\d+)?[sdf]|\{[a-z_]+\}")
STATIC_KEY = re.compile(r'"((?:ui|failure|cosmetic|achievement|cargo)\.[a-zA-Z0-9_.]+)"')


def lines(path):
    for number, value in enumerate(path.read_text(encoding="utf-8-sig").splitlines(), 1):
        if value.strip() and not value.startswith("#"):
            yield number, value


def table(path):
    result = {}
    for number, value in lines(path):
        key, translation = value.split("\t", 1)
        if not key or not translation.strip() or key in result:
            raise ValueError(f"{path.name} line {number} has an empty or duplicate message ID.")
        result[key] = translation
    return result


def languages():
    manifest = LOCALES / "languages.tsv"
    result = {}
    for number, row in lines(manifest):
        fields = row.split("\t")
        if len(fields) not in (2, 3) or not all(field.strip() for field in fields):
            raise ValueError(f"{manifest.name} line {number} needs a code, label, and optional coverage status.")
        code, _ = fields[:2]
        status = fields[2] if len(fields) == 3 else "preview"
        if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]*", code) or code in result or status not in ("preview", "complete"):
            raise ValueError(f"{manifest.name} line {number} has an invalid locale, duplicate code, or unknown status.")
        result[code] = status
    return result


def stations(result, prefix, raw):
    positions = list(STATION.finditer(raw))
    for index, match in enumerate(positions):
        end = positions[index + 1].start() if index + 1 < len(positions) else len(raw)
        result[f"{prefix}.station.{match[1]}"] = raw[match.end():end].strip()


def baseline():
    result = table(LOCALES / "en.tsv")
    first_services = []
    for index, (_, row) in enumerate(lines(CONTENT / "operations.txt"), 1):
        title, brief, routes, stops, services, modifiers, challenge = (field.strip() for field in row.split("|"))
        prefix = f"mission.{index:02d}"
        result[f"{prefix}.title"] = title
        result[f"{prefix}.brief"] = brief
        stations(result, prefix, stops)
        first_services.append([service.split(".")[3].split("+") for service in services.split()])
        route_goals = set()
        for rule in modifiers.split(";"):
            fields = rule.strip().split(":")
            if fields[0] == "route_goal":
                if len(fields) != 4 or not fields[1].isdecimal():
                    raise ValueError(f"{prefix} route goal needs a service number, track, and cutoff.")
                _, service, track, cutoff = fields
                number = int(service)
                if service in route_goals or service != f"{number:02d}" or not 1 <= number <= len(services.split()):
                    raise ValueError(f"{prefix} route goal must name a unique initial service.")
                blocks = {frozenset(pair) for route in routes.split(";")
                          for pair in zip(route.split(), route.split()[1:])}
                if frozenset(track.split("/")) not in blocks or not isfinite(float(cutoff)) or float(cutoff) <= 0:
                    raise ValueError(f"{prefix} route goal must name a connected track and positive cutoff.")
                route_goals.add(service)
                continue
            if len(fields) >= 4 and f"hazard.{fields[0]}" not in result:
                raise ValueError(f"{prefix} timed closure {fields[0]} has no English hazard label.")
            if fields[0] == "cargo":
                if len(fields) != 3 or f"cargo.{fields[2]}" not in result:
                    raise ValueError(f"{prefix} cargo manifest needs a service number and English label.")
                if not fields[1].isdecimal() or not 1 <= int(fields[1]) <= len(services.split()):
                    raise ValueError(f"{prefix} cargo manifest must reference an initial service.")
        if challenge.startswith("route_pair:") and len(route_goals) != int(challenge.split(":")[1]):
            raise ValueError(f"{prefix} route challenge must match the number of authored goals.")
    delivery_ids = set()
    for _, row in lines(CONTENT / "community.txt"):
        mission, service, stop, prop, receipt = (part.strip() for part in row.split("|"))
        index = int(mission)
        number = int(service)
        if index in delivery_ids or not 1 <= index <= len(first_services):
            raise ValueError(f"Invalid or duplicate community delivery for mission {mission}.")
        if not 1 <= number <= len(first_services[index - 1]) or stop not in first_services[index - 1][number - 1]:
            raise ValueError(f"Mission {mission} community delivery must reference an authored service and stop.")
        if not receipt or prop not in {"lanterns", "parcels", "supplies", "festival", "visitors", "produce", "tools"}:
            raise ValueError(f"Mission {mission} community delivery needs visible scenery and a receipt.")
        delivery_ids.add(index)
        result[f"mission.{index:02d}.delivery"] = receipt
    if len(delivery_ids) != len(first_services):
        raise ValueError("Every campaign mission needs a community delivery.")
    for index, (_, row) in enumerate(lines(CONTENT / "endless.txt"), 1):
        title, _, stops, *_ = (field.strip() for field in row.split("|"))
        prefix = f"endless.{index}"
        result[f"{prefix}.title"] = title
        stations(result, prefix, stops)
    for _, row in lines(CONTENT / "timetables.txt"):
        mission, *phases = row.split("|")
        for number, phase in enumerate(phases, 1):
            result[f"mission.{int(mission):02d}.phase.{number}"] = phase.split("~")[1].strip()
    for _, row in lines(CONTENT / "story.txt"):
        mission, *beats = row.split("|")
        for number, beat in enumerate(beats, 1):
            result[f"dialogue.{int(mission):02d}_{number}"] = beat.strip()[2:]
    for _, row in lines(CONTENT / "story_beats.txt"):
        mission, clip, _, beat = row.split("|")
        result[f"dialogue.{int(mission):02d}_{int(clip)}"] = beat.strip()[2:]
    return result


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--template", action="store_true", help="Print the keyed English source inventory as UTF-8 TSV.")
    args = parser.parse_args()
    messages = baseline()
    if args.template:
        sys.stdout.reconfigure(encoding="utf-8")
        for key, value in sorted(messages.items()):
            print(f"{key}\t{value}")
        return

    for path in (ROOT / "shell").rglob("*.gd"):
        content = path.read_text(encoding="utf-8")
        if "Strap.text(" in content:
            raise ValueError(f"{path.name} still uses English text as the localization ID.")
        for key in STATIC_KEY.findall(content):
            if key not in messages:
                raise ValueError(f"{path.name} references missing message {key}.")

    locales = languages()
    for locale in sorted(locales.keys() - {"en", "en_XA"}):
        translations = table(LOCALES / f"{locale}.tsv")
        for key, translation in translations.items():
            base_key = re.sub(r"\.plural\.\d+$", ".plural", key)
            if base_key not in messages:
                raise ValueError(f"{locale} has unknown message {key}.")
            if Counter(PLACEHOLDER.findall(translation)) != Counter(PLACEHOLDER.findall(messages[base_key])):
                raise ValueError(f"{locale} changes the format fields for {key}.")
        missing = sorted(messages.keys() - translations.keys())
        if locales[locale] == "complete" and missing:
            keys = ", ".join(missing[:12])
            raise ValueError(f"Complete locale {locale} is missing {len(missing)} messages: {keys}.")
        print(f"LOCALE {locale}: {len(translations)} validated translations, {len(missing)} English fallbacks")
    print(f"LOCALIZATION {len(messages)} source messages; {len(locales)} registered locales")


if __name__ == "__main__":
    main()
