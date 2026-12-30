"""Export the public version and the build number for a Proactiview tag."""

import argparse
import os
import re
import subprocess
import xml.etree.ElementTree as ET
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
APPROVAL = ".github/approved-version.txt"
# W tej serii TestFlight pokazywał już numery 1000+. Nie cofamy ich w trakcie wydania.
LEGACY_APPLE_VERSION = "5.3.4"


def match_one(text, pattern, field):
    values = re.findall(pattern, text, re.MULTILINE)
    if len(values) != 1:
        raise ValueError(f"Nie można jednoznacznie ustalić pola {field}.")
    return values[0]


def android_build(text):
    return int(match_one(text, r"^def proactiviewReleaseBuild = .*?\?: '([1-9][0-9]*)'", "RELEASE_BUILD"))


def check_sources(root=ROOT):
    version = (root / APPROVAL).read_text(encoding="utf-8").strip()
    if not re.fullmatch(r"[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}", version):
        raise ValueError("Brak prawidłowej zatwierdzonej wersji X.Y.Z.")
    android = (root / "app/build.gradle").read_text(encoding="utf-8")
    apple = (root / "Apple/project.yml").read_text(encoding="utf-8")
    windows = ET.parse(root / "PC/Proactiview.csproj").findtext("./PropertyGroup/Version")
    installer = (root / "PC/Installer.iss").read_text(encoding="utf-8-sig")
    build = android_build(android)
    if build > 65534:
        raise ValueError("Numer kompilacji przekracza zakres wersji Windows.")
    apk = match_one(android, r"^def proactiviewVersionName = .*?\?: '([^']+)'", "versionName")
    marketing = match_one(apple, r'^\s*MARKETING_VERSION:\s*"([^"]+)"\s*$', "MARKETING_VERSION")
    apple_build = match_one(apple, r"^\s*CURRENT_PROJECT_VERSION:\s*([0-9]+)\s*$", "CURRENT_PROJECT_VERSION")
    setup = match_one(installer, r'^\s*#define MyAppVersion "([^"]+)"', "MyAppVersion")
    if apk != version or marketing != version or windows != f"{version}.{build}" or setup != windows or apple_build != str(build):
        raise ValueError(f"Zgoda dotyczy wersji {version}. Sprawdź wersję i numer kompilacji na każdej platformie.")
    return version, build


def check_start(version, first_build):
    if version != LEGACY_APPLE_VERSION and first_build != 1:
        raise ValueError("Pierwsza kompilacja nowej wersji musi mieć numer 1.")


def check_approval_history(version):
    if version == LEGACY_APPLE_VERSION:
        return

    def git(*args):
        return subprocess.check_output(["git", *args], cwd=ROOT, encoding="utf-8").strip()

    if git("rev-parse", "--is-shallow-repository") != "false":
        raise ValueError("Do sprawdzenia początku wersji potrzebna jest pełna historia Git.")
    approved = git("log", "-1", "--format=%H", "--", APPROVAL)
    if not approved or git("show", f"{approved}:{APPROVAL}") != version:
        raise ValueError("Brakuje zatwierdzonej zmiany numeru wersji w Git.")
    check_start(version, android_build(git("show", f"{approved}:app/build.gradle")))


def check_tag(tag, approved):
    match = re.fullmatch(r"v([0-9]+\.[0-9]+\.[0-9]+)(?:\.([1-9][0-9]{0,4}))?", tag)
    if not match or match[1] != approved:
        raise ValueError(f"Tag musi wskazywać zatwierdzoną wersję {approved}.")
    build = int(match[2] or 1)
    if build > 65534:
        raise ValueError("Numer kompilacji przekracza zakres wersji Windows.")
    return build


def validate_request(version, build, tag, requested):
    if requested and requested != version:
        raise ValueError(f"Można wysłać tylko zatwierdzoną wersję {version}.")
    if tag is not None and check_tag(tag, version) != build:
        raise ValueError(f"Tag nie odpowiada numerowi kompilacji {build} w projekcie.")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("tag", nargs="?")
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--check-tag")
    args = parser.parse_args()
    version, build = check_sources()
    check_approval_history(version)
    if args.check_tag is not None:
        # Ponowne pakowanie pobiera kod z istniejącego tagu tej samej wersji.
        check_tag(args.check_tag, version)
        return
    tag = args.tag
    if tag is None and os.environ.get("GITHUB_REF_TYPE") == "tag":
        tag = os.environ["GITHUB_REF_NAME"]
    validate_request(version, build, tag, os.environ.get("INPUT_MARKETING_VERSION", ""))
    print(f"Proactiview {version} ({build})")
    if args.check:
        return

    with Path(os.environ["GITHUB_ENV"]).open("a", encoding="utf-8") as env:
        print(f"RELEASE_VERSION={version}", file=env)
        print(f"RELEASE_BUILD={build}", file=env)
        print(f"WINDOWS_VERSION={version}.{build}", file=env)
        print(f"RELEASE_TITLE=Proactiview {version} build {build}", file=env)
        print(f"MARKETING_VERSION={version}", file=env)
        print(f"APPLE_USE_STORE_NUMBER={int(version == LEGACY_APPLE_VERSION)}", file=env)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, ET.ParseError, subprocess.CalledProcessError) as error:
        raise SystemExit(str(error)) from error
