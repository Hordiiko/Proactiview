# Automated test distribution

Proactiview uses GitHub Actions for repeatable quality checks and test-store distribution.

## Cost controls

- The repository is public and uses only standard GitHub-hosted runners.
- Workflows have timeouts and concurrency limits.
- Store publishing targets Google Play internal testing and Apple TestFlight only.
- Production releases always remain manual.

## Required environments

Create these protected GitHub environments without paid deployment protection rules:

- `google-play-testing`
- `app-store-testflight`

## Google Play configuration

Add these environment secrets to `google-play-testing`:

- `ANDROID_UPLOAD_KEYSTORE_BASE64`
- `ANDROID_UPLOAD_KEYSTORE_PASSWORD`
- `ANDROID_UPLOAD_KEY_PASSWORD`
- `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`

Add this environment variable:

- `PROACTIVIEW_REPORT_ENDPOINT`

The Google service account must be restricted to Proactiview and internal-testing releases. It must not have financial or production-release permissions.

## App Store Connect configuration

Add these environment secrets to `app-store-testflight`:

- `APPLE_DISTRIBUTION_CERTIFICATE_BASE64`
- `APPLE_DISTRIBUTION_CERTIFICATE_PASSWORD`
- `APP_STORE_CONNECT_API_KEY_BASE64`
- `APP_STORE_CONNECT_KEY_ID`
- `APP_STORE_CONNECT_ISSUER_ID`

Add this environment variable:

- `APPLE_DEVELOPMENT_TEAM`

The App Store Connect key should be a team key with access to Proactiview builds and TestFlight. The certificate should be an Apple Distribution certificate exported as a password-protected PKCS#12 file.

## Release flow

The complete operator checklist is in [RELEASING.md](RELEASING.md).

1. Push the completed code to `main` and wait for all platform quality workflows.
2. Create a version tag such as `v4.4`.
3. GitHub Actions uploads Android to internal testing, uploads Apple builds to TestFlight, creates a GitHub Release, and attaches the Windows installer.
4. Apple delivery waits for processing and assigns both platform builds to `wewnetrzni` and `Testerzy zewnętrzni`.
5. Verify test results before any separate manual production promotion.

Both publishing workflows can also be started manually from the Actions page.

## Recovery and maintenance

- `Assign existing TestFlight build` can safely reassign an existing build number to the configured test groups. Repeated runs are idempotent.
- Failed Android lint and Apple test reports are retained for seven days.
- Localization validation blocks newly missing or empty values, broken format placeholders, and new untranslated English text in major locales while allowing the recorded backlog to be reduced gradually.
- Android and Windows quality workflows enforce source-level accessibility contracts in addition to their platform builds.
- Dependabot proposes grouped non-major Android and GitHub Actions updates every Monday. Merge only after all quality checks pass.
- Workflow failures create a deduplicated GitHub issue and close it after recovery.
- Store credentials are checked weekly. Apple certificate warnings are raised at 90, 60, and 30 days. The Google service-account key and App Store Connect API key do not expose fixed expiration dates; their live access is tested instead.
- App Review status is checked every six hours and on demand. One deduplicated GitHub issue records iOS and macOS changes; unchanged checks stay silent, successful completion closes the issue, and the monitor never modifies App Store Connect.
- Encrypted store configuration and tester backups are retained as Actions artifacts for 30 days.
