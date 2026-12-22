#!/usr/bin/env python3
from pathlib import Path


QUALITY = Path(".github/workflows/apple-quality.yml")
TESTFLIGHT = Path(".github/workflows/apple-testflight.yml")


def require(text: str, fragment: str, message: str) -> None:
    if fragment not in text:
        raise SystemExit(message)


quality = QUALITY.read_text(encoding="utf-8")
testflight = TESTFLIGHT.read_text(encoding="utf-8")

require(quality, "pull_request:", "Apple quality must keep pull-request validation.")
require(
    quality,
    "github.event_name != 'pull_request'",
    "Pull requests must be excluded from the private Apple runner.",
)
require(
    quality,
    'fromJSON(\'["self-hosted","macOS","ARM64","proactiview-apple"]\')',
    "Apple quality is missing the restricted private-runner labels.",
)
require(
    testflight,
    'fromJSON(\'["self-hosted","macOS","ARM64","proactiview-apple"]\')',
    "TestFlight is missing the restricted private-runner labels.",
)
if "pull_request_target:" in quality or "pull_request:" in testflight or "pull_request_target:" in testflight:
    raise SystemExit("A privileged Apple workflow must not run untrusted pull-request code.")

for name, text in (("Apple quality", quality), ("TestFlight", testflight)):
    require(
        text,
        "bash .github/scripts/cleanup_apple_runner.sh",
        f"{name} must clean its isolated runner resources.",
    )
    require(text, "if: always()", f"{name} cleanup must run after failures.")

print("Apple private-runner workflow validation passed.")

