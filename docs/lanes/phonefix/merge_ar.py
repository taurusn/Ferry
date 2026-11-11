"""Lane phonefix (copied from lane rest): merges the new strings' Arabic (docs/lanes/phonefix/ar-phonefix.json) into the project's translation file
(docs/loc/ar-translations.json) and writes every translation the file holds into Ferry's String Catalog.
Backs both files up to build/backups/ first. Usage: python3 -I docs/lanes/phonefix/merge_ar.py"""
import json
import pathlib
import re
import shutil
import time

ROOT = pathlib.Path("/Users/hatim/Desktop/ferry")
NEW = ROOT / "docs/lanes/phonefix/ar-phonefix.json"
FILE = ROOT / "docs/loc/ar-translations.json"
CAT = ROOT / "Ferry/Resources/Localizable.xcstrings"
SPEC = re.compile(r"%(?:\d+\$)?(?:lld|ld|d|@|f|\.\d+f)")

stamp = time.strftime("%Y%m%d-%H%M%S")
for f in (FILE, CAT):
    shutil.copy2(f, ROOT / "build/backups" / f"{f.name}.pre-phonefix-{stamp}")

new = json.loads(NEW.read_text())
for k, v in new.items():
    a = sorted(re.sub(r"\d+\$", "", m) for m in SPEC.findall(k))
    b = sorted(re.sub(r"\d+\$", "", m) for m in SPEC.findall(v))
    assert a == b, (k, v)

table = json.loads(FILE.read_text())
added = 0
for k, v in new.items():
    if table.get(k) != v:
        added += 1
    table[k] = v
FILE.write_text(json.dumps(table, ensure_ascii=False, indent=0, sort_keys=True).replace("\n\"", "\n\"") + "\n")

cat = json.loads(CAT.read_text())
strings = cat["strings"]
written = 0
for k, v in table.items():
    e = strings.setdefault(k, {})
    loc = e.setdefault("localizations", {})
    unit = {"stringUnit": {"state": "translated", "value": v}}
    if loc.get("ar") != unit:
        loc["ar"] = unit
        written += 1
CAT.write_text(json.dumps(cat, ensure_ascii=False, indent=2, sort_keys=True, separators=(",", " : ")) + "\n")
print(f"translation file: {len(table)} strings ({added} new or changed); catalog: {written} written, {len(strings)} keys")
