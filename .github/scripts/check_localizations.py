import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BASELINE = ROOT / ".github/localization-baseline.json"


def android_keys(path):
    root = ET.parse(path).getroot()
    return {
        element.attrib["name"]
        for element in root
        if "name" in element.attrib and element.attrib.get("translatable", "true") != "false"
    }


def apple_keys(path):
    pattern = re.compile(r'^\s*"((?:\\.|[^"\\])*)"\s*=', re.MULTILINE)
    return set(pattern.findall(path.read_text(encoding="utf-8-sig")))


missing_by_file = {}
android_base = android_keys(ROOT / "app/src/main/res/values/strings.xml")
for path in sorted((ROOT / "app/src/main/res").glob("values-*/strings.xml")):
    missing = sorted(android_base - android_keys(path))
    if missing:
        missing_by_file[str(path.relative_to(ROOT)).replace("\\", "/")] = missing

for filename in ("Localizable.strings", "InfoPlist.strings"):
    base = apple_keys(ROOT / "Apple/Resources/en.lproj" / filename)
    for path in sorted((ROOT / "Apple/Resources").glob(f"*.lproj/{filename}")):
        missing = sorted(base - apple_keys(path))
        if missing:
            missing_by_file[str(path.relative_to(ROOT)).replace("\\", "/")] = missing

if "--write-baseline" in sys.argv:
    BASELINE.write_text(
        json.dumps(missing_by_file, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"Wrote localization baseline for {len(missing_by_file)} files.")
    sys.exit(0)

baseline = json.loads(BASELINE.read_text(encoding="utf-8"))
errors = []
for path, missing in missing_by_file.items():
    new_missing = sorted(set(missing) - set(baseline.get(path, [])))
    if new_missing:
        errors.append(f"{path}: newly missing {', '.join(new_missing)}")

if errors:
    print("Localization validation failed:")
    print("\n".join(errors))
    sys.exit(1)

print("Localization validation passed.")
