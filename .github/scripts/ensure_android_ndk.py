"""Sprawdza narzędzie do usuwania symboli z bibliotek natywnych na maszynach Linux w CI."""

import os
import re
import subprocess
from pathlib import Path


def ensure_ndk(sdk, build_file):
    versions = re.findall(r"""^\s*ndkVersion\s*=\s*['"]([0-9]+\.[0-9]+\.[0-9]+)['"]\s*$""",
                          build_file.read_text(encoding="utf-8"), re.MULTILINE)
    if len(versions) != 1:
        raise ValueError("Oczekiwano jednej wersji NDK w app/build.gradle.")
    version = versions[0]
    strip = sdk / "ndk" / version / "toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip"
    if not strip.is_file():
        tools = sdk / "cmdline-tools/latest/bin"
        if (tools / "android").is_file():
            command = [tools / "android", f"--sdk={sdk}", "sdk", "install", f"ndk/{version}"]
        else:
            command = [tools / "sdkmanager", f"--sdk_root={sdk}", f"ndk;{version}"]
        subprocess.run(command, check=True, stdin=subprocess.DEVNULL)
    subprocess.run([strip, "--version"], check=True)


if __name__ == "__main__":
    ensure_ndk(Path(os.environ["ANDROID_HOME"]), Path(__file__).resolve().parents[2] / "app/build.gradle")
