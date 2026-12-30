# Releasing Proactiview

Production store releases remain manual. A version tag distributes test builds, prepares a GitHub Release draft, and builds the Android APK and Windows downloads in GitHub Actions.

## Versioning policy

Keep the public version unchanged while correcting and retesting the same planned release. Each replacement package must only receive a higher technical build number: `CFBundleVersion` for iOS and macOS, and `versionCode` for Android. Increase the public Apple marketing version and Android `versionName` only when starting a genuinely new release. For example, fixes made before publishing 5.0.5 remain 5.0.5 and are delivered as successive Apple builds and Android version codes.

## Release checklist

1. Confirm that `main` contains the intended code and that Android, Apple, and Windows quality workflows are green.
2. Use `vX.Y.Z` for build 1 of a new public version. For later builds, append the build number to the tag, for example `v5.3.4.2` for build 2 of 5.3.4. Keep Android's versionName and Apple's marketing version at 5.3.4. Increase the APK versionCode on every GitHub build. Google Play and TestFlight use their own increasing technical build numbers.
3. Create and push one annotated tag:

   ```text
   git tag -a v5.3.4.2 -m "Proactiview 5.3.4 build 2"
   git push origin v5.3.4.2
   ```

4. Monitor `Publish Android internal test`, `Create GitHub release`, the platform quality workflows and any requested TestFlight delivery. The tag `v5.3.4` skips automatic TestFlight delivery. Manual Apple releases remain available.
5. Download the `Proactiview-Android-unsigned` artifact from the GitHub release workflow and sign it with the original GitHub APK signing key. Verify its package `pl.proactivelive.app`, version, and signing certificate against a release from the same signing channel, such as the GitHub APK in 4.4. Attach it as `Proactiview-Android.apk`.
6. Verify that the draft contains the signed APK, the portable Windows ZIP, and the Windows installer. Publish the release and mark it as latest.
7. Test the delivered Android, iOS, macOS, and Windows builds.
8. Promote builds to production only after a separate manual approval in each store.

The Windows updater compares the public version first and the build number second. Use a new tag for each build so that installed clients can detect the update. The first build uses a three-part tag for compatibility with older Windows clients.

GitHub and Google Play use `pl.proactivelive.app` with separate signing certificates. Android allows one installation of this package. Moving between APKs with different signing certificates requires exporting app data and reinstalling.

## Ray-Ban Meta

For a release with glasses support, configure the Meta application ID and client token in GitHub Actions as `META_APP_ID` and `META_CLIENT_TOKEN`. Use the values for the target Meta project in the GitHub APK build and the `google-play-testing` and `app-store-testflight` environments. The release builds show the controls when both values are present. Android debug builds use Meta Developer Mode.

For Android, register the package `pl.proactivelive.app` and the signature of the distribution channel in Meta Wearables Developer Center. The GitHub APK and Google Play builds use different signing certificates. For iOS, use the [release configuration](../Apple/RayBan.md). Invite testers to the Meta beta separately.

## Apple releases

`Publish Apple TestFlight` archives the shared iPhone and iPad app and the separate macOS app. The workflow uploads both builds to App Store Connect and assigns them to the configured TestFlight groups after processing. External testing follows Apple’s beta review process. Track the upload and build number in the workflow summary. [Apple’s TestFlight guidance](https://developer.apple.com/testflight/) · [TestFlight publishing workflow](https://github.com/paoscripts/Proactiview/actions/workflows/apple-testflight.yml)

## Recovery

- Re-running a tagged workflow keeps the same public version and creates a new store build number.
- Run the GitHub Release workflow manually with an existing tag and select Android only to build the unsigned APK. Select Windows only to rebuild and replace the Windows downloads.
- Failed workflows create one deduplicated GitHub issue. A later successful run closes it automatically.
- Do not delete and recreate a public version tag after customers or testers have received it. Create a new build tag instead.

## Encrypted store backups

`Backup store configuration` runs every Sunday and can also be started manually. It exports Google Play tracks and tester lists, plus App Store Connect TestFlight groups and tester memberships. Each export is encrypted before upload and retained for 30 days.

To decrypt an artifact locally, use the backup password and run:

```text
openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -in backup.tar.gz.enc -out backup.tar.gz
tar -xzf backup.tar.gz
```

Backups are reference material for recovery. They never restore or modify store configuration automatically.
