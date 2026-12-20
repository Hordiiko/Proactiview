#!/usr/bin/env bash
set -euo pipefail

version_code=$1
version_name=$2
output=$3
package=pl.proactivelive.app
[[ "$version_code" =~ ^[0-9]+$ ]]
[[ "$version_name" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]]

umask 077
work=$(mktemp -d)
trap 'rm -f -- "$work/key.pem" "$work/generated.json" "$work/universal.apk"; rmdir -- "$work"' EXIT
printf '%s' "$GOOGLE_PLAY_SERVICE_ACCOUNT_JSON" | jq -er '.private_key' > "$work/key.pem"
client_email=$(printf '%s' "$GOOGLE_PLAY_SERVICE_ACCOUNT_JSON" | jq -er '.client_email')
unset GOOGLE_PLAY_SERVICE_ACCOUNT_JSON
now=$(date +%s)
header=$(printf '%s' '{"alg":"RS256","typ":"JWT"}' | openssl base64 -A | tr '+/' '-_' | tr -d '=')
payload=$(jq -nc --arg iss "$client_email" --argjson iat "$now" --argjson exp "$((now + 600))" \
  '{iss:$iss,scope:"https://www.googleapis.com/auth/androidpublisher",aud:"https://oauth2.googleapis.com/token",iat:$iat,exp:$exp}' \
  | openssl base64 -A | tr '+/' '-_' | tr -d '=')
unsigned="$header.$payload"
signature=$(printf '%s' "$unsigned" | openssl dgst -sha256 -sign "$work/key.pem" -binary \
  | openssl base64 -A | tr '+/' '-_' | tr -d '=')
token=$(curl --silent --show-error --fail --max-time 30 \
  --data-urlencode 'grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer' \
  --data-urlencode "assertion=$unsigned.$signature" \
  'https://oauth2.googleapis.com/token' | jq -er '.access_token')
printf '::add-mask::%s\n' "$token"

api="https://androidpublisher.googleapis.com/androidpublisher/v3/applications/$package/generatedApks/$version_code"
count=0
for attempt in {1..30}; do
  status=$(curl --silent --show-error --max-time 20 --output "$work/generated.json" --write-out '%{http_code}' \
    --header "Authorization: Bearer $token" "$api")
  case "$status" in
    200)
      count=$(jq '[.generatedApks[]? | select(.generatedUniversalApk.downloadId != null)] | length' "$work/generated.json")
      if (( count > 0 )); then break; fi
      ;;
    404|429|5??) ;;
    *) echo "Could not read the generated Google Play APKs (HTTP $status)." >&2; exit 1 ;;
  esac
  echo "Waiting for Google Play to generate the universal APK for build $version_code ($attempt/30)."
  sleep 15
done
if (( count != 1 )); then
  echo "Expected exactly one Play-signed universal APK for build $version_code, found $count." >&2
  exit 1
fi

download_id=$(jq -er '[.generatedApks[] | select(.generatedUniversalApk.downloadId != null)][0].generatedUniversalApk.downloadId | @uri' "$work/generated.json")
certificate=$(jq -er '[.generatedApks[] | select(.generatedUniversalApk.downloadId != null)][0].certificateSha256Hash' "$work/generated.json" \
  | tr -d ':' | tr '[:upper:]' '[:lower:]')
[[ "$certificate" =~ ^[0-9a-f]{64}$ ]]
curl --silent --show-error --fail --location --max-time 180 --output "$work/universal.apk" \
  --header "Authorization: Bearer $token" "$api/downloads/$download_id:download?alt=media"
unset token

sdk_root=${ANDROID_HOME:-${ANDROID_SDK_ROOT:?Android SDK is required}}
apksigner=$(find "$sdk_root/build-tools" -type f -name apksigner | sort -V | tail -n 1)
test -x "$apksigner"
signatures=$("$apksigner" verify --print-certs "$work/universal.apk")
actual=$(sed -nE 's/^(Signer #[0-9]+|V[0-9]+\.[0-9]+ Signer:) certificate SHA-256 digest:[[:space:]]*([[:xdigit:]]{64})[[:space:]]*$/\2/p' <<< "$signatures" \
  | tr '[:upper:]' '[:lower:]')
if ! grep -Fxq "$certificate" <<< "$actual"; then
  printf 'Play metadata certificate SHA-256: %s\n' "$certificate" >&2
  grep -i 'SHA-256 digest' <<< "$signatures" >&2 || true
  echo "APK certificate differs from Play metadata." >&2
  exit 1
fi
badging=$("$(dirname "$apksigner")/aapt" dump badging "$work/universal.apk")
[[ "$badging" == *"package: name='$package' versionCode='$version_code' versionName='$version_name'"* ]] \
  || { echo "APK package or version differs from the Play build." >&2; exit 1; }
mv -- "$work/universal.apk" "$output"
printf 'Verified Play-signed APK %s, version %s (%s), certificate SHA-256 %s.\n' \
  "$package" "$version_name" "$version_code" "$certificate"
