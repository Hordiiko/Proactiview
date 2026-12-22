# Releasing Proactiview

Production store releases remain manual. A version tag distributes test builds, prepares a GitHub Release draft, and builds the Android APK and Windows downloads in GitHub Actions.

## Versioning policy

Keep the public version unchanged while correcting and retesting the same planned release. Each replacement package must only receive a higher technical build number: `CFBundleVersion` for iOS and macOS, and `versionCode` for Android. Increase the public Apple marketing version and Android `versionName` only when starting a genuinely new release. For example, fixes made before publishing 5.0.5 remain 5.0.5 and are delivered as successive Apple builds and Android version codes.

## Release checklist

1. Confirm that `main` contains the intended code and that Android, Apple, and Windows quality workflows are green.
2. Choose the next semantic version in the form `X.Y` or `X.Y.Z`.
3. Create and push one annotated tag:

   ```text
   git tag -a v4.5 -m "Release 4.5"
   git push origin v4.5
   ```

4. Monitor `Publish Android internal test`, `Publish Apple TestFlight`, `Create GitHub release`, and the platform quality workflows.
5. Download the `Proactiview-Android-unsigned` artifact from the GitHub release workflow and sign it with the original GitHub APK signing key. Verify its package `pl.proactivelive.app`, version, and signing certificate against a release from the same signing channel, such as the GitHub APK in 4.4. Attach it as `Proactiview-Android.apk`.
6. Verify that the draft contains the signed APK, the portable Windows ZIP, and the Windows installer. Publish the release and mark it as latest.
7. Test the delivered Android, iOS, macOS, and Windows builds.
8. Promote builds to production only after a separate manual approval in each store.

The tag supplies the shared public version and release notes. Build numbers remain unique per workflow run.

GitHub and Google Play use `pl.proactivelive.app` with separate signing certificates. Android allows one installation of this package. Moving between APKs with different signing certificates requires exporting app data and reinstalling.

## Apple releases

`Publish Apple TestFlight` archives the shared iPhone and iPad app and the separate macOS app. The workflow uploads both builds to App Store Connect and assigns them to the configured TestFlight groups after processing. External testing follows Apple’s beta review process. Track the upload and build number in the workflow summary. [Apple’s TestFlight guidance](https://developer.apple.com/testflight/) · [TestFlight publishing workflow](https://github.com/paoscripts/Proactiview/actions/workflows/apple-testflight.yml)

## Recovery

- Re-running a tagged workflow keeps the same public version and creates a new store build number.
- Run the GitHub Release workflow manually with an existing tag and select Android only to build the unsigned APK. Select Windows only to rebuild and replace the Windows downloads.
- Failed workflows create one deduplicated GitHub issue. A later successful run closes it automatically.
- Do not delete and recreate a public version tag after customers or testers have received it. Create a patch version instead.

## Encrypted store backups

`Backup store configuration` runs every Sunday and can also be started manually. It exports Google Play tracks and tester lists, plus App Store Connect TestFlight groups and tester memberships. Each export is encrypted before upload and retained for 30 days.

To decrypt an artifact locally, use the backup password and run:

```text
openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -in backup.tar.gz.enc -out backup.tar.gz
tar -xzf backup.tar.gz
```

Backups are reference material for recovery. They never restore or modify store configuration automatically.
