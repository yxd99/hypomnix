# Hypomnix roadmap

The ten phases come from section 13 of the product brief. This file is the durable record of the plan and its status; each phase that has started has its own feature document in `odd/tasks/`.

## Phases as written in the brief

> 1. Preparación del entorno, instalación de skills y análisis.
> 2. Propuesta de identidad visual y experiencia de usuario.
> 3. Aprobación de diseño.
> 4. Arquitectura y fundamentos de la aplicación.
> 5. Gestión del portapapeles y memoria temporal.
> 6. Persistencia cifrada de elementos guardados.
> 7. Implementación de la interfaz nativa.
> 8. Configuración e integración con macOS.
> 9. Pruebas, seguridad y optimización.
> 10. Firma, notarización y distribución mediante Homebrew.
>
> Cada fase debe tener objetivos, entregables y criterios de aceptación.

## Plan and status

| # | Phase | Deliverable | Acceptance criterion | Status |
|---|---|---|---|---|
| 1 | Environment and skills | Skills installed, analysis | Skills verified on disk | Done |
| 2 | Identity and experience | `PRODUCT.md`, visual directions, tokens, mockups (`design/proposal.html`) | Approved by the owner | Done |
| 3 | Design gate | Frozen direction | No UI is built without approval | Done |
| 4 | Foundations | Git repo, XcodeGen, Swift package, CI with tests | Build and tests pass in CI | Done, PR #1 (`odd/tasks/foundations.md`) |
| 5 | Clipboard and memory | Pasteboard monitor with adaptive polling, `HistoryStore`, capacity policy | Capacity, duplicate and own-copy tests pass | Done, PR #2 (`odd/tasks/clipboard-memory.md`) |
| 6 | Encrypted persistence | Keychain key, AES-GCM, SQLite, file bookmarks | Round-trip test; temporary items are never written | Done, PR #3 (`odd/tasks/kept-persistence.md`) |
| 7 | Native interface | Menu bar popover and its states | Parity with the approved design; keyboard and VoiceOver | In review, PR #4 (`odd/tasks/native-ui.md`) |
| 8 | macOS integration | Settings window, launch at login (SMAppService), notifications | Every settings section works | In progress (`odd/tasks/macos-integration.md`) |
| 9 | Quality | Security audit, Instruments measurements | No serious findings; CPU and memory use measured | Done on branch, manual checklist passed (`odd/tasks/quality.md`, `docs/MANUAL-CHECKLIST.md`) |
| 10 | Distribution | GitHub Actions release of the ad-hoc signed app (zip, SHA-256, appcast), Sparkle updates; Developer ID and notarization ready behind secrets; no Homebrew cask (owner decision) | A tagged release publishes the app and an installed copy updates itself | Done, PR #7, releases v0.1.0 and v0.1.1, update checked by hand (`odd/tasks/distribution.md`, `docs/RELEASING.md`) |

## Carried over

- Phase 4: Release builds now carry the hardened-runtime flag (`flags=0x10002(adhoc,runtime)`); Developer ID signing waits for a membership. Bundle id confirmed as `dev.yesidhernandez.Hypomnix` (phase 10).
- Phase 6: open verifier advisories A3 and A5 to A8 (`odd/tasks/kept-persistence.md`).
- Phase 7: keyboard, keep animation, VoiceOver and Increase Contrast not yet checked by hand; keep and release use SF Symbols stand-ins; a re-copied kept item returns to its first-copy order after relaunch; re-copying several files writes only the first URL.
- Phase 9: X-da0babc7c8 (CI installed Homebrew tools unpinned) fixed in phase 10 by `scripts/install-tools.sh` (fixed versions, SHA-256 checked).
- Licensing: PolyForm Noncommercial 1.0.0. Phase 10 must ship `LICENSE.md` (with its Required Notice) inside the app bundle and the cask. Phase 10: bundled in `Contents/Resources` and attached to every release; no cask.
