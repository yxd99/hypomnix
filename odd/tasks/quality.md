# Feature: quality (Phase 9)
Objective: security audit, fixes for every carried-over advisory and bug, CPU and memory measured with Instruments. Branch `yxd99/phase-9`; delivery ask-on-risk; runner `swift test` (HypomnixKit) plus app build.

## Specs
- S1 Security audit: "Utiliza Security Audit para revisar el diseño de seguridad y las decisiones de almacenamiento." Roadmap criterion: "No serious findings". Findings are real and observed: "No inventes resultados de auditorías ni puntuaciones".
- S2 Serious audit findings are fixed, test first.
- S3 A3: duplicate-hash rows hidden on restore.
- S4 A5: key migration from the login keychain to the data protection keychain, without losing existing kept items.
- S5 A6: whole-row rollback/replay and unauthenticated meta high-water mark (local attacker).
- S6 A7: `user_version` unchecked, no `busy_timeout`.
- S7 A8: preview text keeps old file names after rename.
- S8 Phase 7: a re-copied kept item returns to its first-copy order after relaunch.
- S9 Phase 7: re-copying several files writes only the first URL.
- S10 Measurements: "Bajo consumo de memoria y CPU." Roadmap criterion: "CPU and memory use measured". Observed numbers (idle, under text/image/file load) recorded here; brief rule "Evita retener innecesariamente elementos grandes en memoria."
- S11 Optimization only where a measurement justifies it.
- S12 Manual checklist for the owner: keyboard, keep animation, VoiceOver, Increase Contrast (phase 7); launch at login, notification prompt, appearance switch, capacity change on a full table (phase 8).

## Tasks
- [x] T1 S1: security audit with the security-audit skill, findings recorded in Log. delegated (mapping trigger: whole-codebase read) — L3
- [x] T2 S2: fix audit findings. inline — memory findings F-ab23b9923f, F-b15990a454, F-d4e4363a7f fixed (see L5); CI finding X-da0babc7c8 moved to phase 10 (L6)
- [x] T3 S3: A3. inline — d90b4a7
- [x] T4 S4: A5 key migration (high risk: stored data, Keychain; independent verifier). inline — aa82f8a + follow-up, verifier PASS (L9)
- [x] T5 S5: A6. inline (high risk: security) — 121af78, verifier PASS (L12)
- [x] T6 S6: A7. inline — see L7
- [x] T7 S7: A8. inline — see L7
- [x] T8 S8: re-copied kept order. inline — see L13
- [x] T9 S9: multi-file re-copy. inline — see L14
- [ ] T10 S10: Instruments measurements. inline
- [ ] T11 S11: optimizations justified by T10. inline
- [ ] T12 S12: manual checklist doc. inline

## Log
- L1 2026-12-12 user: "comienza la fase 9"
- L2 2026-12-12 user: "Si, metamos todo de una vez que sea alcance de la fase 9" (all carried-over items of phases 6 and 7 are in scope).
- L3 2026-12-12 T1 audit (security-audit skill, unit review mode, commit 7645d98, 4 of 4 units, second check, cross-unit pass round 1, history lens; report kept outside the repo in ~/security-audit-skill/hypomnix/run-1/FINAL-REPORT.md). Assumed attacker: another app or same-user process writing the pasteboard or the disk; no network attacker. Result: 0 critical, 0 high, 0 medium, 4 low, all confirmed by the second check: F-ab23b9923f no total byte budget for in-RAM payloads (HistoryStore.swift:51, about capacity x 20 MiB); F-b15990a454 pasteboard data read in full before the size limits (SystemPasteboard.swift:41-43); F-d4e4363a7f image preview decoded on the main actor with no pixel-dimension limit (PreviewPane.swift:133-147); X-da0babc7c8 CI installs Homebrew tools unpinned (ci.yml:26). Stated invariants checked and held: temporary items never written to disk, key only in Keychain and non-synchronizable, AES-GCM with clear columns as context, no privacy-control bypass, logs carry kinds and counts only. Not run (not applicable): lifecycle pass (no sessions or tokens), variant search (no finding at medium or above), entry-point pass, dependency checks (no package dependencies). Roadmap criterion "No serious findings" is met before fixes.
- L4 2026-12-12 user: "necesito que no consuma mucha ram, no entiendo porque tendria 4gb de cache, necesito lo mas liter". Decision: 64 MiB ceiling for the content of temporary items (the 4 GB was the theoretical worst case of 200 places x 20 MiB, not real use).
- L5 T2 evidence: HistoryStore drops the oldest temporaries over `defaultTemporaryByteBudget` (64 MiB), never kept items, never the clip being captured; SystemPasteboard reads only what ClipExtractor uses (file references from every item; from the first item its text, else its first image), because NSPasteboard has no public API to learn a size without copying the data, so one large representation is still read once; the preview decodes no image over 50 megapixels (`maxPreviewPixels`, read from the header). RED observed for each (compile error, 3 failing pasteboard tests, compile error), then GREEN: 124 package tests pass, swiftlint --strict clean, app builds. Open: X-da0babc7c8 (unpinned Homebrew tools in CI) needs an owner decision, CI is delivery infrastructure.
- L6 2026-12-12 user: "Si, dejemos para la fase 10 y sigue con a3-a8". X-da0babc7c8 recorded under Carried over in docs/ROADMAP.md.
- L7 T3/T6/T7 evidence: A3 restore keeps the lowest accession per content and deletes the duplicate row (RED: 2 failed expectations). A7 the store refuses a newer `user_version` and leaves it untouched (`SQLiteError.unsupportedSchema`), busy timeout 2000 ms (RED: compile errors). A8 file previews are rebuilt from the resolved URLs, so renames show (RED confirmed by reverting the line). 128 package tests pass, lint clean.
- L8 T4 evidence: KeychainKeyStore moves an existing login-keychain key into the data protection keychain (same key), deletes the login copy only after the copy succeeded, keeps the login key when the copy fails, removes a leftover identical login copy, never makes a new key while one exists. SecItem access moved behind internal protocol KeychainItems so the migration is tested with a fake (the data protection keychain is unavailable to unsigned builds). RED: compile error; GREEN: 132 package tests, lint clean. Not covered: a data protection key that differs from the login key (only possible if a signed build ran before this fix; none was shipped).
- L9 Independent verifier (T4): PASS, no blockers, 5 of 5 checks. Advisory fixed: a failed login keychain read was swallowed (`try?`) and could make a new key; it now fails the launch instead (RED: new key made; GREEN: 133 package tests, lint clean). Remaining advisories, not fixed: no tests for a non-entitlement data protection read error, malformed login data, or the duplicate-item race between two launches (all reviewed safe by reading).
- L10 2026-12-12 user: "si, vamos con la opción 1" (A6: authenticate the highest-number counter and document the replay limit; no Keychain anti-rollback counter).
- L11 T5 evidence: the counter is tagged with HMAC-SHA256 (key derived from the storage key with HKDF, info "hypomnix.meta.v1") in a new table meta_tags; a missing or invalid tag makes the counter 0, and loadAll returns the max of the verified counter and the authenticated rows. No legacy path for untagged stores: the app was never distributed. Replay limit documented in SECURITY.md (Known limits). RED: edited counter returned 999; GREEN: 134 package tests, lint clean.
- L12 Independent verifier (T5): PASS, 5 of 5 checks, 10 SQLite repository tests pass. Advisories, both accepted: a tampered counter plus a deleted top row lets that deleted number be reused (the documented replay limit, L10); a store from before 121af78 has no tag, so its counter reads 0 until the next keep (no distributed store exists).
- L13 T8 evidence: HistoryStore.promote and a re-capture of a kept item's content now re-seal its row with the new copy date and the original kept date (kept dates held in memory from restore and keep); best effort, skipped while another write for the item is in progress. capture and promote became async (all callers already awaited). RED: 2 failed expectations; GREEN: 136 package tests, lint clean, app builds.
- L14 T9 evidence: PasteboardPort.write takes a list of items; re-copying a file reference with several files writes one fileURL item per file (origin marker on the first item), as Finder does; other kinds still write one item. RED: only the first URL written; GREEN: 138 package tests (new monitor and SystemPasteboard tests), lint clean, app builds.
