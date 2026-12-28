#!/usr/bin/env python3
"""Holds the README to the code, in what a machine can check:

    python scripts/readme-check.py

- the apps in its tables are those there are, by the names they have, and their number;
- the number of test screens, which scenes.json, run.sh and the references agree on;
- every folder of the repository is in "Where things are", and every path named exists;
- it says how things are: no versions, dates, history, or other makers' names.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
README = (ROOT / "README.md").read_text(encoding="utf-8")
SCENES = ROOT / "tests" / "visual"
wrong = []


def differ(what, here, there, where):
    for name in sorted(there - here):
        wrong.append(f"{what} {name} is in {where}, not in the README")
    for name in sorted(here - there):
        wrong.append(f"{what} {name} is in the README, not in {where}")


def section(title):
    found = re.search(rf"^## {re.escape(title)}\n(.*?)(?=^## |\Z)", README, re.M | re.S)
    if not found:
        wrong.append(f'the README has no "{title}"')
    return found.group(1) if found else ""


def entry_name(file):
    head = file.read_text(encoding="utf-8").split("\n[Desktop Action", 1)[0]
    if re.search(r"^NoDisplay=true", head, re.M | re.I):
        return None
    name = re.search(r"^Name=(.*)$", head, re.M)
    return name.group(1).strip() if name else None


folders = {line.split("/")[0] for line in subprocess.run(
    ["git", "-C", str(ROOT), "ls-files", "-co", "--exclude-standard"], capture_output=True, text=True, check=True).stdout.splitlines() if "/" in line and (ROOT / line).is_file()}
folders = {folder for folder in folders if (ROOT / folder).is_dir()}

# The apps: a folder of its own with a launcher entry that is shown.
own = {name for file in (ROOT / "apps").glob("*/*.desktop") if (name := entry_name(file))}
renamed = re.search(r"^NATIVE_NAMES = \{(.*?)^\}", (ROOT / "system/icons/waveos-app-icons").read_text(encoding="utf-8"), re.M | re.S)
others = set(re.findall(r'^\s*"[^"]+\.desktop": "([^"]+)"', renamed.group(1), re.M)) if renamed else set()
if not others:
    wrong.append("system/icons/waveos-app-icons: its NATIVE_NAMES could not be read")
apps = section("The apps")
first, _, second = apps.partition("Other programs")
differ("the app", set(re.findall(r"^\| \*\*(.+?)\*\* \|", first, re.M)), own, "the apps' folders")
differ("the app", set(re.findall(r"^\| \*\*(.+?)\*\* \|", second, re.M)), others, "system/icons/waveos-app-icons")
said = re.search(r"(\d+) apps of its own", README)
if not said or int(said.group(1)) != len(own):
    wrong.append(f"WaveOS has {len(own)} apps of its own; the README says {said.group(1) if said else 'nothing'}")

# The test screens.
scenes = set(json.loads((SCENES / "scenes.json").read_text(encoding="utf-8"))["scenes"])
run = re.sub(r"^\s*#.*$", "", (SCENES / "run.sh").read_text(encoding="utf-8"), flags=re.M)
taken = set(re.findall(r"\bshot ([a-z][\w-]*)", run)) | set(re.findall(r"^app .* ([a-z][\w-]*)$", run, re.M))
pictures = {file.stem for file in (SCENES / "reference").glob("*.png")}
for where, names in (("run.sh", taken), ("the references", pictures)):
    for name in sorted(scenes ^ names):
        wrong.append(f"the test screen {name} is in only one of tests/visual's scenes.json and {where}")
said = re.search(r"(\d+) screens", README)
if not said or int(said.group(1)) != len(scenes):
    wrong.append(f"there are {len(scenes)} test screens; the README says {said.group(1) if said else 'nothing'}")

# The folders, and every path that is named.
named = {name for row in re.findall(r"^\| (`.*?) \|", section("Where things are"), re.M) for name in re.findall(r"`([^`]+)`", row)}
differ("the folder", named, folders, "the repository")
for path in set(re.findall(r"\b((?:scripts|tests|iso|framework|core|distribution|experiments)/[\w./-]*\w)", README)):
    if not (ROOT / path).exists():
        wrong.append(f"the README names {path}, which there is not")

# How things are, and nothing else.
for number, line in enumerate(README.splitlines(), 1):
    for pattern, what in ((r"\b(Apple|macOS|Macs?|MacBook|Tahoe|Finder|Safari|App Store|Spotlight|Mission Control|QuickTime|Launchpad|Siri|iCloud|AirDrop|AirPlay)\b", "another maker's name"),
                          (r"(?i)\b(no longer|used to|formerly|previously|now|new in|changelog|coming soon|planned|will be|soon)\b", "history or plans"),
                          (r"\bv?\d+\.\d+\.\d+\b", "a version"),
                          (r"\b(19|20)\d\d-\d\d(-\d\d)?\b|\b\d{1,2} (January|February|March|April|May|June|July|August|September|October|November|December)\b", "a date")):
        # "Update Now" is what a button says.
        for match in re.finditer(pattern, line.replace("Update Now", "")):
            wrong.append(f'README.md:{number}: {what}: "{match.group(0)}"')

print("\n".join(wrong) or f"the README agrees with the code: {len(own)} apps, {len(scenes)} test screens")
sys.exit(1 if wrong else 0)
