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
| 9 | Quality | Security audit, Instruments measurements | No serious findings; CPU and memory use measured | Not started |
| 10 | Distribution | Developer ID signing, notarization, cask in the owner's tap, GitHub Actions | `brew install --cask hypomnix` works | Not started |

## Carried over

- Phase 4: the Debug ad-hoc signature shows no hardened-runtime flag; verify with Developer ID signing in phase 10. The bundle id `app.hypomnix.Hypomnix` is a placeholder until the owner confirms it.
- Phase 6: open verifier advisories A3 and A5 to A8 (`odd/tasks/kept-persistence.md`).
- Phase 7: keyboard, keep animation, VoiceOver and Increase Contrast not yet checked by hand; keep and release use SF Symbols stand-ins; a re-copied kept item returns to its first-copy order after relaunch; re-copying several files writes only the first URL.
- Phase 9: audit finding X-da0babc7c8 (CI installs Homebrew tools unpinned, `ci.yml:26`) accepted until phase 10: pin the tools by downloading official release binaries with a verified SHA-256 when CI is reworked for release.
- Licensing: PolyForm Noncommercial 1.0.0. Phase 10 must ship `LICENSE.md` (with its Required Notice) inside the app bundle and the cask.
