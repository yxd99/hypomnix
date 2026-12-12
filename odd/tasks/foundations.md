# Feature: foundations (Phase 4)
Objective: repository, project generation, modular package, domain model with capacity rules, CI. Branch: feat/foundations. Delivery: ask-on-risk. Test runner: `swift test` (HypomnixKit) + `xcodebuild test` (app).

## Specs
- S1 Repository: git repo, .gitignore for Xcode/SwiftPM, README stub; design docs committed.
- S2 Project: XcodeGen `project.yml` generating Hypomnix.xcodeproj; app target macOS 26.0, Swift 6 strict concurrency, Hardened Runtime on, App Sandbox off, LSUIElement (menu bar only).
- S3 Modular package `Packages/HypomnixKit` with targets Domain (pure, no AppKit), Application, Infrastructure, Presentation; tests per target.
- S4 Domain rules (from user brief, verbatim): "El historial tendrá una capacidad predeterminada de 25 elementos." "Los elementos guardados cuentan dentro del límite visual y de capacidad, pero nunca se eliminan automáticamente." "Eliminar primero el elemento temporal más antiguo." "Nunca eliminar automáticamente un elemento guardado." "Si los elementos guardados superan el límite configurado, conservarlos todos y eliminar los temporales." "Informar al usuario cuando no exista capacidad para nuevos elementos temporales." "El usuario podrá modificar el límite desde la configuración." "Evita duplicados en el historial."
- S5 CI: GitHub Actions workflow running package tests and app build on macOS runner.
- S6 Tooling: SwiftLint + SwiftFormat configs.
- Assumption: no visual components beyond an app shell placeholder until Phase 7.

## Tasks
- [x] T1 S1,S6 inline — repo bootstrap + tooling configs (commit pending: SSH signing passphrase)
- [x] T2 S2,S3 inline — XcodeGen project + package skeleton building (xcodebuild BUILD SUCCEEDED; commit pending)
- [x] T3 S4 inline (TDD) — Domain: ClipItem, Retention, History aggregate, dedup (RED: empty Domain target; GREEN: 17 tests; commit pending)
- [ ] T4 S5 inline — CI workflow (written; unverified until first push)

## Log
- L1 (2026-12-12) User: "lo acepto asi" — accepting macOS 26+ minimum and App Sandbox off; proceed to Phase 4 per the initial brief (section 13 phase 4: "Arquitectura y fundamentos de la aplicación").
- L2 (2026-12-12) User on logo.jpeg: "Eliminalo, fue el primer logo que tenia pensado, pero puedes eliminarlo" — moved to Trash, not committed.
- L3 Evidence: swift test 17+1 passed; swiftlint --strict clean; swiftformat --lint clean; xcodebuild Debug BUILD SUCCEEDED; Info.plist LSUIElement=true, LSMinimumSystemVersion=26.0; no app-sandbox entitlement.
- L4 Pending: Debug ad-hoc signature shows no hardened-runtime flag although ENABLE_HARDENED_RUNTIME=YES; verify with Developer ID signing in Phase 10. Bundle id `app.hypomnix.Hypomnix` is a placeholder until the user confirms an identifier. Commits blocked: git commit signing (ssh, ~/.ssh/github_sign) needs the key passphrase.
- Next: commit T1-T4, then Phase 5 (pasteboard monitor + in-memory store).
