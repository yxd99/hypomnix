# Feature: distribution (Phase 10)
Objective: versioned GitHub Releases of the `.app` built by GitHub Actions, in-app updates with Sparkle 2, final bundle id, license in the bundle, a friendlier README. Branch `yxd99/phase-10`; delivery ask-on-risk; runner `swift test` (HypomnixKit) plus app build.

## Specs
- S1 Bundle id `dev.yesidhernandez.Hypomnix` (owner: "Si, confirmo dev.yesidhernandez.Hypomnix"). Identifiers derived from the old placeholder (Keychain service, logger subsystem, own-copy pasteboard marker) move to the new prefix.
- S2 Release: "con el .App dentro de github me parece bien, no necesariamente de homebrew". A pushed version tag builds the Release app in GitHub Actions and publishes a GitHub Release with the zipped `.app` and its SHA-256 checksum. Homebrew cask is out of scope for this phase. Brief: "Releases versionados en GitHub", "Checksums SHA-256", "Automatización mediante GitHub Actions".
- S3 Signing: the owner has no Apple Developer Program membership ("No, no tengo"). Builds ship ad-hoc signed with Hardened Runtime. Developer ID signing and notarization steps exist in the workflow but run only when their secrets are present; the required secrets are documented. Brief: "No inventes credenciales, firmas, checksums ni resultados de notarización. Identifica qué configuraciones y secretos serán necesarios para la distribución real."
- S4 Updates: "agrega también los updates por si se hace una actualización". Sparkle 2 (owner choice), EdDSA-signed updates, appcast at `https://github.com/yxd99/hypomnix/releases/latest/download/appcast.xml`. Automatic checks: Sparkle asks on the second launch (owner choice "Preguntar en el 2º arranque"); no network request before consent. A manual "Check for Updates…" action and an automatic-checks toggle in Settings > General.
- S5 `LICENSE.md` with its `Required Notice:` line ships inside the app bundle and in the release assets.
- S6 README: "mejora el README.md para que sea mas friendly y llamativo y no un README basico generado por IA".
- S7 Carried over X-da0babc7c8: CI installs Homebrew tools unpinned (ci.yml:26). The release workflow must not repeat it.
- S8 Assumption to verify: with ad-hoc signing, the kept-items Keychain key stays readable after an update replaces the app with a newer build. If it does not, the owner decides before the first release.

## Tasks
- [x] T1 S1: bundle id and derived identifiers. inline (high risk item 1: persisted identity; independent verifier at feature end) — see L9
- [ ] T2 S8: Keychain survives an ad-hoc update. inline — needs two published releases; moved to docs/MANUAL-CHECKLIST.md phase 10 (L12)
- [x] T3 S4: Sparkle 2 integration, Settings toggle, Check for Updates. inline (high risk items 2 and 5) — L10, L11; end-to-end update pending in manual checklist
- [x] T4 S5: LICENSE.md in the bundle. inline — L9
- [x] T5 S2 S3 S7: release workflow, pinned tools, docs/RELEASING.md with required secrets. inline (high risk item 5) — L12; not yet run on GitHub
- [x] T6 S6: README rewrite. inline — L13
- [x] T7: ROADMAP status and carried-over items. inline — L13

## Log
- L1 2026-12-12 user: "Comienza la fase 10"
- L2 Exploration: keychain holds only an "Apple Development" identity, no "Developer ID Application". Bundle id still a placeholder.
- L3 user: "No, no tengo, hay impedimento?" Answer: no impediment for an own distribution; costs are the Gatekeeper prompt on first open, no official Homebrew cask, and a possible Keychain prompt after updates (S8).
- L4 user: "Si, con el .App dentro de github me parece bien, no necesariamente de homebrew, agrega también los updates por si se hace una actualización, ademas mejora el README.md para que sea mas friendly y llamativo y no un README basico generado por IA"
- L5 user choices: updates "Sparkle 2 (Recomendado)"; default "Preguntar en el 2º arranque (Recomendado)".
- L6 user: "Yo tengo mi dominio que es yesidhernandez.dev quizás saque una landing para esta extension que seria hypomnix.yesidhernandez.dev" then "Si, confirmo dev.yesidhernandez.Hypomnix". Appcast lives on GitHub releases, not the landing.
- L7 Forecast: about 600 authored changed lines, over the 400 budget; the chain strategy question is asked before the commit that crosses it.
- L8 user choice on delivery: "Un solo PR (Recomendado)", commits per unit.
- L9 T1/T4: placeholder ids replaced (project.yml, KeychainKeyStore service `dev.yesidhernandez.Hypomnix.storage`, logger subsystems, own-copy marker, test names). Existing dev kept items stay on disk but are unreadable with the new key (the owner was told before confirming the id in L6). The new id also starts fresh preferences (new defaults domain) and leaves any login item registered under the old id; pre-release dev installs only. LICENSE.md copied to Contents/Resources (checked in the built bundle). Release build shows `flags=0x10002(adhoc,runtime)`.
- L10 T3 RED/GREEN: two new SettingsViewModel tests failed to compile (no `automaticUpdateChecks`), then pass. Sparkle 2.10.1 pinned (`exactVersion`), only in the App target; HypomnixKit stays dependency-free. Updater starts only when `SUPublicEDKey` is set; `SUEnableAutomaticChecks` absent so Sparkle asks on the second launch.
- L11 Observed: the ad-hoc Release build crashed at launch, `mapping process and mapped file (non-platform) have different Team IDs` (library validation vs Sparkle.framework). Owner question "Cual recomiendas ya que no sacare de momento la licencia de apple por ahora, o que la gente haga el clone del repo y ellos lo compilen?"; answer: exception plus build-from-source section. User: "Si, avanza con la excepción y el README". Config/AdHoc.entitlements (disable-library-validation) by default, Config/DeveloperID.entitlements (empty) for Developer ID builds. Relaunch: alive after 4 s.
- L12 T5: release.yml on tags v*.*.*; dry run locally with a throwaway openssl ed25519 key (not committed) produced zip, sha256 and an appcast with `sparkle:edSignature`. The dry run caught CFBundleShortVersionString fixed at 1.0 in Info.plist: now `$(MARKETING_VERSION)` / `$(CURRENT_PROJECT_VERSION)`, rebuilt shows 0.1.0 / 7. scripts/install-tools.sh pins XcodeGen 2.49.1, SwiftLint 0.65.1, SwiftFormat 0.64.8, gitleaks 8.30.1 with SHA-256 computed from the downloads (gitleaks matches its upstream checksums file); a wrong checksum exits 1. actionlint clean. Not run on GitHub; Developer ID and notarization paths unverified (no credentials). Binary is arm64 only. S8 cannot be checked without two published releases.
- L13 T6/T7: README rewritten (screenshots from SnapshotRenders, install with Open Anyway, updates, keyboard, build from source); claims checked against code. docs/RELEASING.md, ROADMAP, PRODUCT distribution line, MANUAL-CHECKLIST phase 10 section. Checks: 140 package tests pass, swiftlint --strict clean, swiftformat clean, Debug and Release builds succeed.
- L14 Independent verifier (read-only, scratch copies): S1-S7 PASS locally, S8 not verifiable locally; no blockers. Advisories fixed: secret temp files removed by `trap` on failure, SC2155, L9 wording. Open advisories: Developer ID path may need Sparkle helpers re-signed (RELEASING says unverified); update toggle can show on in a build without a key until the next refresh (dev builds only); S8 needs the owner's decision before the first tag.
