#!/usr/bin/env bash
set -euo pipefail

if [[ -n "${PROACTIVIEW_CI_SIMULATOR_ID:-}" ]]; then
  xcrun simctl shutdown "$PROACTIVIEW_CI_SIMULATOR_ID" 2>/dev/null || true
fi

for path in \
  "$RUNNER_TEMP/Proactiview-DerivedData" \
  "$RUNNER_TEMP/Proactiview-iOS.xcarchive" \
  "$RUNNER_TEMP/Proactiview-macOS.xcarchive" \
  "$RUNNER_TEMP/Proactiview-iOS-upload" \
  "$RUNNER_TEMP/Proactiview-macOS-upload" \
  "$RUNNER_TEMP/AppleTests.xcresult" \
  "$RUNNER_TEMP/appstoreconnect"; do
  if [[ -e "$path" ]]; then
    case "$path" in
      "$RUNNER_TEMP"/Proactiview-*|"$RUNNER_TEMP"/AppleTests.xcresult|"$RUNNER_TEMP"/appstoreconnect)
        rm -rf -- "$path"
        ;;
      *)
        echo "Refusing to remove unexpected path: $path" >&2
        exit 1
        ;;
    esac
  fi
done

