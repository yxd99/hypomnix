# Feature: macos-integration (Phase 8)
Objective: native Settings window and macOS integration (launch at login, appearance, notifications). Branch `feat/macos-integration`; delivery ask-on-risk; runner `swift test` (HypomnixKit) plus app build.

## Specs
- S1 Separate native window: "Debe ser una ventana independiente y nativa de macOS, no otra vista dentro del menú emergente." `Settings { TabView }`, `Form` `.formStyle(.grouped)`, tabs General, History, Content, Privacy, About; opens with ⌘, and from the popover gear.
- S2 General: "Iniciar con macOS." (SMAppService main app), "Apariencia: sistema, claro u oscuro.", "Notificaciones." Proposal copy: "Only when the table is full or a kept file goes missing."
- S3 History: "Capacidad máxima." (default 25, proposal: "Kept items count toward capacity but are never removed automatically."), "Cantidad de elementos temporales y guardados." (proposal: "5 kept · 14 temporary · 6 free" plus a bar), "Limpiar historial temporal." ("Removes everything on the table that is not kept." Clear…), "Administrar elementos guardados." ("Review, release or delete kept items." Manage…).
- S4 Content: toggles for text, images, files. Proposal copy: "Plain text, rich text and HTML.", "PNG, JPEG and TIFF. Images over 20 MB are skipped.", "Remembers where a file is, never its contents.", note "Password managers mark what they copy as concealed. Hypomnix never records those items." Changes apply to the running monitor.
- S5 Privacy & Security: temporary explanation ("Temporary items live only in memory. They are never written to disk and disappear when Hypomnix quits or the Mac restarts."), encryption explanation ("Kept items are encrypted (AES-GCM) with a key stored in your Keychain. Nothing is synced or sent anywhere."), "Estado de permisos." (clipboard access from `accessBehavior`), local storage location with Show in Finder, "Eliminar permanentemente todos los elementos guardados." ("Permanently deletes every kept item. This cannot be undone." Delete all…, destructive confirmation).
- S6 About: wordmark, version and build, tagline "Your memory, within reach.", "Enlaces al repositorio y licencia."
- S7 Preferences persist across launches (UserDefaults; preferences only, never clipboard content). Brief rule: "El usuario podrá modificar el límite desde la configuración."
- S8 Notifications respect system permission: ask through UNUserNotificationCenter only when the user turns them on; never include clipboard content in a notification.

## Tasks
- [x] T1 S7 S3 S4: settings model (persisted preferences, applied to store capacity and capture policy) with tests. inline — 869ee5b
- [x] T2 S3 S5: store operations: clear temporaries (exists), delete all kept, counts. inline — 869ee5b
- [x] T3 S1-S6: Settings views and snapshots. inline — d75abad
- [x] T4 S2 S8: launch at login, appearance, notifications wiring in the app. inline — 510bc0f (manual check pending)

## Log
- L1 2026-12-12 user: "Comienza la fase 8 mejor tu pero agrega el brief y claude alli, para tener eso en el mismo PR"
- L2 docs/BRIEF.md and CLAUDE.md committed first (a9d22a2).
- L3 Open: no LICENSE file exists; About cannot link a license until the owner picks one.
- L4 Evidence: 115 package tests pass (Preferences 3, storage round trip 1, delete-all-kept 2, Settings view model 5); lint strict clean; app builds and launches. Settings panes rendered through NSHostingView (ImageRenderer does not draw Form) in light and dark and checked against proposal §8.
- L5 Assumptions: capacity range 5 to 200 (brief fixes only the default 25); clipboard access shows "System default" when `accessBehavior` is the system default; the stored file is `kept.sqlite` (proposal mock said collection.db); notifications carry counts only, never names or content; "Manage…" opens a Collection sheet inside Settings.
- L6 Not verified by hand: launch at login with an ad-hoc signed Debug build (SMAppService may refuse it until Developer ID signing in phase 10), notification permission prompt, appearance switch, capacity change on a full table. AppEnvironment wiring has no unit tests (app target).
- L7 2026-12-12 user: "Es que quiero que sea de codigo abierto, pero que no se venda, se puede distribuir normal pero no vender". Chosen PolyForm Noncommercial 1.0.0 (official text from polyformproject/polyform-licenses), described as source-available because a no-sale license is not OSI open source. About links Source code and License.
