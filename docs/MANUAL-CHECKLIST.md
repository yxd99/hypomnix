# Manual checklist

Checks that automated tests cannot make: they need a person, the real menu bar, System Settings or assistive technology. Run them on a Release build before each release, and mark each line with the date and the result.

Use synthetic content only. Never use real passwords or personal data.

## Menu and keyboard (phase 7)

- [x] Open the menu from the menu bar icon. The newest item is at the top and selected.
- [x] `↑` and `↓` move the selection. `Return` copies the selected item and closes the menu.
- [x] `Space` opens the preview. With the preview open, `↑` and `↓` move through items and the preview follows. `Escape` closes the preview.
- [x] `⌘K` keeps the selected item, and pressing it again releases it. The keep animation plays once and does not stutter.
- [x] `⌘1` shows the collection, `⌘0` shows all items.
- [x] `Delete` asks before removing a kept item.
- [x] `⌘,` opens Settings.

## Accessibility (phase 7)

- [x] VoiceOver (`⌘F5`): each row reads its kind, its text or file name, and whether it is kept with its number. Buttons have names.
- [x] VoiceOver: the preview and the delete confirmation can be reached and read.
- [x] System Settings → Accessibility → Display → Increase contrast: text, separators and the kept marker stay readable in light and dark.
- [x] Reduce motion on: the keep animation is replaced or removed.

## Settings (phase 8)

- [x] Launch at login: turn it on, log out and back in, the app starts. Turn it off, it no longer starts.
- [x] Notifications: the first time it is turned on, macOS asks for permission. With permission denied in System Settings, Settings shows "Notifications are turned off for Hypomnix in System Settings."
- [x] Appearance: System, Light and Dark change the menu and Settings at once.
- [x] Capacity: fill the table with temporary items, then lower the capacity. The oldest temporary items go away; kept items stay.
- [x] Capture toggles: with Images off, a copied image is not captured; the same for Text and Files.

## Phase 9 fixes

- [x] Copy a kept item again from the menu, quit and relaunch: it is still at the top.
- [x] Copy several files in Finder, copy that item again from the menu, paste into a Finder folder: every file is pasted.
- [x] Copy a very large image (for example 10000 × 8000): the preview shows its size and does not freeze the menu.
- [x] Copy text from a password manager: it is not captured.

## Memory and CPU (phase 9)

Reference numbers from the phase 9 measurements (`odd/tasks/quality.md`, L15): about 20 MB at rest, a plateau of about 90–105 MB under a heavy copy load (temporary items are capped at 64 MiB), CPU near zero at rest.

- [x] Activity Monitor → Memory: at rest after launch, Hypomnix uses about 20 MB.
- [x] After a day of normal use, memory stays below about 110 MB and CPU at rest stays near 0 %.

## Phase 10: release and updates

Needs the Sparkle key set up (`docs/RELEASING.md`) and two tagged releases, for example `v0.1.0` then `v0.1.1`.

- [ ] Download `Hypomnix-0.1.0.zip` from the release page; `shasum -a 256 -c Hypomnix-0.1.0.zip.sha256` prints `OK`.
- [ ] First open is blocked; System Settings › Privacy & Security › Open Anyway opens it; the H appears in the menu bar.
- [ ] Settings › About shows version 0.1.0; `Contents/Resources/LICENSE.md` is inside the app.
- [ ] Keep an item, quit and open again: Sparkle asks on this second launch whether to check automatically; the answer shows in Settings › General.
- [ ] After `v0.1.1` is published, Settings › General › Check for Updates… offers 0.1.1, installs it and relaunches; About shows 0.1.1.
- [ ] After the update the kept item is still there. Write down whether macOS asked for Keychain access (expected once, choose Always Allow).
- [ ] Little Snitch or `nettop` before the second-launch answer: no connection from Hypomnix.
