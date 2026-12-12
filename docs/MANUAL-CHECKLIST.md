# Manual checklist

Checks that automated tests cannot make: they need a person, the real menu bar, System Settings or assistive technology. Run them on a Release build before each release, and mark each line with the date and the result.

Use synthetic content only. Never use real passwords or personal data.

## Menu and keyboard (phase 7)

- [ ] Open the menu from the menu bar icon. The newest item is at the top and selected.
- [ ] `↑` and `↓` move the selection. `Return` copies the selected item and closes the menu.
- [ ] `Space` opens the preview. With the preview open, `↑` and `↓` move through items and the preview follows. `Escape` closes the preview.
- [ ] `⌘K` keeps the selected item, and pressing it again releases it. The keep animation plays once and does not stutter.
- [ ] `⌘1` shows the collection, `⌘0` shows all items.
- [ ] `Delete` asks before removing a kept item.
- [ ] `⌘,` opens Settings.

## Accessibility (phase 7)

- [ ] VoiceOver (`⌘F5`): each row reads its kind, its text or file name, and whether it is kept with its number. Buttons have names.
- [ ] VoiceOver: the preview and the delete confirmation can be reached and read.
- [ ] System Settings → Accessibility → Display → Increase contrast: text, separators and the kept marker stay readable in light and dark.
- [ ] Reduce motion on: the keep animation is replaced or removed.

## Settings (phase 8)

- [ ] Launch at login: turn it on, log out and back in, the app starts. Turn it off, it no longer starts.
- [ ] Notifications: the first time it is turned on, macOS asks for permission. With permission denied in System Settings, Settings shows "Notifications are turned off for Hypomnix in System Settings."
- [ ] Appearance: System, Light and Dark change the menu and Settings at once.
- [ ] Capacity: fill the table with temporary items, then lower the capacity. The oldest temporary items go away; kept items stay.
- [ ] Capture toggles: with Images off, a copied image is not captured; the same for Text and Files.

## Phase 9 fixes

- [ ] Copy a kept item again from the menu, quit and relaunch: it is still at the top.
- [ ] Copy several files in Finder, copy that item again from the menu, paste into a Finder folder: every file is pasted.
- [ ] Copy a very large image (for example 10000 × 8000): the preview shows its size and does not freeze the menu.
- [ ] Copy text from a password manager: it is not captured.

## Memory and CPU (phase 9)

Reference numbers from the phase 9 measurements (`odd/tasks/quality.md`, L15): about 20 MB at rest, a plateau of about 90–105 MB under a heavy copy load (temporary items are capped at 64 MiB), CPU near zero at rest.

- [ ] Activity Monitor → Memory: at rest after launch, Hypomnix uses about 20 MB.
- [ ] After a day of normal use, memory stays below about 110 MB and CPU at rest stays near 0 %.
