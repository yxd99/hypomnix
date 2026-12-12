# Releasing Hypomnix

A release is a pushed tag. `.github/workflows/release.yml` builds the app, packages it, signs the update for Sparkle and publishes a GitHub release.

## Quick path

1. Merge everything for the release into `main`.
2. Tag and push:
   ```bash
   git tag v0.2.0
   git push origin v0.2.0
   ```
3. Watch the **Release** workflow. When it passes, the release page holds:
   - `Hypomnix-0.2.0.zip`, the app
   - `Hypomnix-0.2.0.zip.sha256`, its checksum
   - `appcast.xml`, the update feed installed apps read
   - `LICENSE.md`

The tag sets the version: `v0.2.0` becomes `CFBundleShortVersionString` 0.2.0. The workflow run number becomes `CFBundleVersion`, which Sparkle compares, so it always grows. Tags must look like `v1.2.3`.

Installed apps read `https://github.com/yxd99/hypomnix/releases/latest/download/appcast.xml`, which always points at the newest non-prerelease release.

## One-time setup: the update key

Sparkle refuses any update that is not signed with your EdDSA key. Without the key the workflow stops before publishing.

1. Build once locally (`xcodegen generate`, then build in Xcode) so the Sparkle package is downloaded, then run its key tool from the derived data folder:
   ```bash
   <DerivedData>/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys
   ```
   It saves the private key in your login Keychain and prints the public key.
2. Put the public key in `project.yml` under `SPARKLE_PUBLIC_ED_KEY` and commit it. It is not a secret.
3. Export the private key and store it as the repository secret `SPARKLE_PRIVATE_ED_KEY`:
   ```bash
   <...>/bin/generate_keys -x /path/outside/the/repo/sparkle-private-key
   gh secret set SPARKLE_PRIVATE_ED_KEY < /path/outside/the/repo/sparkle-private-key
   rm /path/outside/the/repo/sparkle-private-key
   ```

> [!WARNING]
> Keep a backup of the private key (it stays in your login Keychain). Losing it means installed copies can never be updated again: without a Developer ID, Sparkle has no way to rotate keys.

## Secrets

| Secret | Needed | What it is |
|---|---|---|
| `SPARKLE_PRIVATE_ED_KEY` | Always | EdDSA private key from `generate_keys -x` |
| `DEVELOPER_ID_CERTIFICATE_P12` | For Developer ID | "Developer ID Application" certificate and key, exported as `.p12`, base64 encoded |
| `DEVELOPER_ID_CERTIFICATE_PASSWORD` | For Developer ID | Password of that `.p12` |
| `DEVELOPMENT_TEAM` | For Developer ID | Apple Team ID (10 characters) |
| `NOTARY_API_KEY_P8` | For notarization | App Store Connect API key (`.p8`), base64 encoded |
| `NOTARY_API_KEY_ID` | For notarization | Key ID of that API key |
| `NOTARY_API_ISSUER_ID` | For notarization | Issuer ID shown in App Store Connect › Users and Access › Integrations |

Set each one with `gh secret set <NAME>`. Never commit them.

## Signing today: ad-hoc

Hypomnix has no Apple Developer Program membership yet, so releases are **ad-hoc signed** with Hardened Runtime and are **not notarized**. What that means:

- macOS blocks the first open. Users approve it once in System Settings › Privacy & Security › Open Anyway (the README explains this).
- An ad-hoc signature has no Team ID, so library validation would refuse the embedded `Sparkle.framework` (`mapping process and mapped file (non-platform) have different Team IDs`). `Config/AdHoc.entitlements` adds `com.apple.security.cs.disable-library-validation` for that reason only. The rest of Hardened Runtime stays on.
- Each build has a different ad-hoc identity. The kept-items key lives in the login keychain, whose access list names the build that created it, so after an update macOS may ask once to allow access.

## Moving to Developer ID

When a membership exists, add the Developer ID and notarization secrets above. The workflow then, with no code change:

1. Imports the certificate into a temporary keychain.
2. Builds with `CODE_SIGN_IDENTITY="Developer ID Application"`, the Team ID, a secure timestamp and `Config/DeveloperID.entitlements`, which drops the library-validation exception.
3. Notarizes with `notarytool` and staples the ticket before packaging.

Not verified yet: no Developer ID build has run. Check the first one with `spctl --assess --type execute -vv Hypomnix.app` and confirm that Sparkle's helpers inside the framework are signed with the same identity (`codesign -dv --verbose=4`).

## Tools in CI

`scripts/install-tools.sh` installs XcodeGen, SwiftLint, SwiftFormat and gitleaks at fixed versions and checks each download against its SHA-256. To update a tool, change its URL and checksum there in one reviewed commit.
