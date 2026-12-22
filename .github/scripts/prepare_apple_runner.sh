#!/usr/bin/env bash
set -euo pipefail

mode="${1:-simulator}"
case "$mode" in
  simulator|build) ;;
  *) echo "Unsupported Apple runner preparation mode: $mode" >&2; exit 2 ;;
esac

required_free_gib="${APPLE_RUNNER_MIN_FREE_GIB:-20}"
available_kib="$(df -Pk "$RUNNER_TEMP" | awk 'NR == 2 { print $4 }')"
required_kib="$((required_free_gib * 1024 * 1024))"
if [[ ! "$available_kib" =~ ^[0-9]+$ ]] || (( available_kib < required_kib )); then
  echo "Apple runner requires at least ${required_free_gib} GiB free in $RUNNER_TEMP." >&2
  df -h "$RUNNER_TEMP" >&2
  exit 1
fi

echo "Apple runner: ${RUNNER_NAME:-unknown}"
echo "Host: $(scutil --get ComputerName 2>/dev/null || hostname)"
echo "Architecture: $(uname -m)"
echo "Free space: $((available_kib / 1024 / 1024)) GiB"
xcodebuild -version
echo "iOS SDK: $(xcrun --sdk iphoneos --show-sdk-version)"

if [[ "$mode" == build ]]; then
  exit 0
fi

simulator_name="Proactiview CI"
runtime_id="$(xcrun simctl list runtimes available --json | python3 -c '
import json, re, sys
runtimes = json.load(sys.stdin).get("runtimes", [])
ios = []
for runtime in runtimes:
    identifier = runtime.get("identifier", "")
    if runtime.get("platform") != "iOS" and not identifier.startswith("com.apple.CoreSimulator.SimRuntime.iOS-"):
        continue
    version = tuple(int(part) for part in re.findall(r"\d+", runtime.get("version", "0")))
    generic = bool(re.fullmatch(r"com\.apple\.CoreSimulator\.SimRuntime\.iOS-\d+-\d+", identifier))
    ios.append((version, generic, identifier))
if not ios:
    raise SystemExit("No available iOS simulator runtime was found.")
print(max(ios)[2])
')"

device_type_id="$(xcrun simctl list devicetypes --json | python3 -c '
import json, sys
devices = json.load(sys.stdin).get("devicetypes", [])
preferred = [item for item in devices if item.get("name") == "iPhone 17 Pro"]
if not preferred:
    preferred = [item for item in devices if item.get("name", "").startswith("iPhone") and "SE" not in item.get("name", "")]
if not preferred:
    raise SystemExit("No iPhone simulator device type was found.")
print(preferred[0]["identifier"])
')"

simulator_id="$(xcrun simctl list devices available --json | python3 -c '
import json, sys
runtime, name = sys.argv[1:]
devices = json.load(sys.stdin).get("devices", {}).get(runtime, [])
matches = [item["udid"] for item in devices if item.get("name") == name and item.get("isAvailable", True)]
print(matches[0] if matches else "")
' "$runtime_id" "$simulator_name")"

if [[ -z "$simulator_id" ]]; then
  while IFS= read -r stale_id; do
    [[ -n "$stale_id" ]] && xcrun simctl delete "$stale_id"
  done < <(xcrun simctl list devices --json | python3 -c '
import json, sys
name = sys.argv[1]
for devices in json.load(sys.stdin).get("devices", {}).values():
    for item in devices:
        if item.get("name") == name:
            print(item["udid"])
' "$simulator_name")
  simulator_id="$(xcrun simctl create "$simulator_name" "$device_type_id" "$runtime_id")"
fi

xcrun simctl boot "$simulator_id" 2>/dev/null || true
xcrun simctl bootstatus "$simulator_id" -b
{
  echo "PROACTIVIEW_CI_SIMULATOR_ID=$simulator_id"
  echo "PROACTIVIEW_CI_SIMULATOR_NAME=$simulator_name"
} >> "$GITHUB_ENV"
echo "Simulator: $simulator_name ($simulator_id)"

