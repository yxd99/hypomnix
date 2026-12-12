# Feature: native-ui (Phase 7)
Objective: build the approved menu bar popover (design/proposal.html sections 3–7, 9–12; surface brief .impeccable/surfaces/app-menubar.md) in SwiftUI. Branch: feat/native-ui. Delivery: ask-on-risk. Test runner: `swift test --package-path Packages/HypomnixKit`.

## Specs
- S1 Tokens (proposal §3): Stone ramp s0–s10; semantic colors surface.wall/label/labelHover, text.primary/secondary, line.hairline/strong, accent.kept, accent.destructive, light/dark exactly as the table; Increase Contrast moves hairlines one ramp step stronger; spacing 2·4·6·8·12·16·20·24, radius.label 6, radius.control 5, popover.width 340. Focus uses the system keyboard focus color. "bronze text never sits on the light wall, only on a label".
- S2 Type (§4): SF Pro; item preview .body 13 pt one size; metadata 11 pt tabular figures; section 10 pt semibold caps +0.1em ("On the table", "Collection"); accession SF Mono 11 pt semibold "H·0012", bronze, never on temporary items; empty state headline 15 pt semibold. "Truncate, never shrink."
- S3 Popover (§7.1): header drawn wordmark (bronze H crossbar) + Settings gear (⌘,); section "On the table" with "N of 25" capacity count; six latest label cards up front, the rest one scroll away ("17 more below"); selected row reveals Copy again, Keep/Release, then Delete set apart by empty space; footer hints "Copy ↩ Keep ⌘K Collection ⌘1". Opaque wall color, no blur material.
- S4 Rows (§9 HistoryItemRow): type glyph or thumbnail · one-line preview (+ optional detail line) · time or accession number; states rest, hover, pressed, focused, selected (stronger border + 1 pt soft shadow), disabled (missing file: dims, says "Moved or deleted", copy disabled), kept (1 pt bronze frame + H·#### — never color alone), kept + selected. SF Symbols: text.alignleft, textformat, chevron.left.forwardslash.chevron.right, photo, doc, link, questionmark.folder, doc.on.doc, trash; keep/kept/release custom symbols (assumption: SF Symbols stand-ins until custom symbols are drawn).
- S5 States (§7.2): empty "Your memory is waiting." / "Copy anything. It stays here until you quit, unless you keep it."; capacity banner "No room on the table" / "All 25 places hold kept items, so new copies are not being remembered." with "Raise limit…" and "Review collection"; Collection filter (⌘1 collection only / ⌘0 everything) titled "Collection N of 25".
- S6 Preview (§7.2, §9): Space or 400 ms rest opens a side preview; text first ~600 characters with character count; image downsampled (max 520 px) with dimensions, size, type; file name, parent folder, kind, missing state. Metadata rows Type / Size / Copied / Status ("On the table · forgotten on quit" or kept).
- S7 Keyboard and VoiceOver (§11): ↑↓ move, ↩ copy again and close, ⌘K keep/release, ⌫ delete (kept items ask first, native confirmation with destructive role), Space preview, ⌘1/⌘0, ⌘,. VoiceOver row "Text. Meeting moved to 4:30, room 3B. Copied 10:42. Temporary."; kept "… Kept, number H 12."; custom actions Copy again, Keep, Release, Delete; announcements "Kept as H 12", "Deleted".
- S8 Motion (§10): keep 240 ms ease-out (number condenses, frame turns bronze); release 160 ms; delete 180 ms collapse (Reduce Motion: crossfade 120 ms); new copy 200 ms spring no bounce; preview 120 ms fade after 400 ms; Reduce Motion = instant.
- S9 Menu bar glyph: monochrome template image of the label card with the H.
- S10 Verify by looking (§12): snapshot renders of row states × light/dark compared against the proposal.

## Tasks
- [x] T1 S1,S2 inline — Presentation tokens (palette, type, spacing, motion) — f720f7c, 3f2d21b
- [x] T2 S3–S7 inline TDD — HistoryViewModel + row formatting (container logic, fake actions) — e4b6a7f
- [x] T3 S3–S5,S9 inline — Views: header/wordmark, label card row, list, empty, banner, footer, glyph — 8072767
- [x] T4 S6–S8 inline — Preview pane, keyboard, VoiceOver, keep stamp motion — 8072767 (manual check pending)
- [x] T5 S10 inline — App wiring + snapshot renders + visual comparison against proposal — d486ded

## Log
- L1 (2026-12-12) User: "Ya hice merge, sigue con la fase 7".
- L2 Impeccable comp-led gates (comp-spec, font-match, browser capture) target web pages; native build verifies with SwiftUI ImageRenderer snapshots against proposal screenshots instead (stated deviation).
- L3 Theme resolves from SwiftUI environment (colorScheme, colorSchemeContrast) instead of dynamic NSColor so ImageRenderer snapshots follow light/dark. ImageRenderer does not draw ScrollView content: snapshots use a static stack (`staticRendering` environment flag).
- L4 Visual comparison against proposal §7.1 (headless Chrome capture of the section vs ImageRenderer PNGs, light/dark, empty, capacity full). Fixed after first look: selected border uses text.primary, footer bands with hairlines ("N more below" centered; Copy/Keep left, Collection right), wordmark 13 pt tall, keep action tinted bronze as in the comp.
- L5 Evidence: Presentation tests 19 (contrast 13 pairs, formatter 6, view model 10), total 99 passed; lint clean; app build succeeded and launched. Assumptions: keep/release use SF Symbols `rectangle.badge.plus` / `rectangle.badge.minus` until custom symbols are drawn; Settings scene is a placeholder (Phase 8); "Raise limit…" opens Settings.
- L6 Not yet verified by hand: keyboard map, hover preview, keep stamp animation, VoiceOver announcements, Increase Contrast, copy-and-close.
- L7 2026-12-12 user: "Veo que cuando se abre el detalle, la view se coloca en centro y queda poco estetico el movimiento, y si mejor se abre desde el centro?" Preview now opens inside the popover (fixed 340 pt width, scale 0.96 to 1 plus fade from center; fade only with Reduce Motion). Space toggles, Esc or click closes, arrows move and the preview follows. The 400 ms hover-open was removed because the in-place preview would cover the row under the pointer.
- L8 2026-12-12 user approved: eye button in row actions opens the preview with the mouse; footer hint "Preview ␣".
- L9 2026-12-12 user: "Pero agrega un icon de regresar en el detalle". Preview has a "‹ Back" button (Esc hint at right); click-anywhere-to-close removed so text in the preview can be selected without closing.
