# Releasing Proactiview

Production store releases remain manual. A version tag distributes test builds, prepares a GitHub Release draft, and builds the Android APK and Windows downloads in GitHub Actions.

## Release checklist

1. Confirm that `main` contains the intended code and that Android, Apple, and Windows quality workflows are green.
2. Choose the next semantic version in the form `X.Y` or `X.Y.Z`.
3. Create and push one annotated tag:

   ```text
   git tag -a v4.4 -m "Release 4.4"
   git push origin v4.4
   ```

4. Monitor `Publish Android internal test`, `Publish Apple TestFlight`, `Create GitHub release`, and the platform quality workflows.
5. Download the unsigned `Proactiview-Android-GitHub-unsigned` artifact from the release workflow and sign it with the existing GitHub APK signing key. Verify that its package is `pl.proactivelive.app.github`, that its version code is newer than the previous GitHub APK, and that its signing certificate matches the previous GitHub testing release. Attach it as `Proactiview-Android-GitHub.apk`.
6. Verify that the draft contains the signed APK, the portable Windows ZIP, and the Windows installer. Publish the release and mark it as latest.
7. Test the delivered Android, iOS, macOS, and Windows builds.
8. Promote builds to production only after a separate manual approval in each store.

The tag supplies the shared public version and release notes. Build numbers remain unique per workflow run.

The GitHub APK is a separate testing application named `Proactiview – wersja testowa`. It can be installed alongside the Google Play application and must never use the Google Play package name or replace a store installation.

## Recovery

- Re-running a tagged workflow keeps the same public version and creates a new store build number.
- The GitHub Release workflow updates an existing release and replaces its Windows downloads. To rebuild Windows packaging from an existing tag using the current workflow, run it manually with that tag and select Windows only.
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
