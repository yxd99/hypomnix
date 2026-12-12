# Feature: kept-persistence (Phase 6)
Objective: persist only kept items, encrypted at rest, restore them at launch. Branch: feat/kept-persistence. Delivery: ask-on-risk. Test runner: `swift test --package-path Packages/HypomnixKit`.

## Specs
- S1 Brief: "Los elementos conservados se almacenan localmente de forma cifrada." "Nunca se sincronizan." Only kept items are written to disk; temporaries never.
- S2 Key: per-install 256-bit key in the macOS Keychain, `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, not synchronizable. Created on first use, never written elsewhere, never logged.
- S3 Encryption: AES-GCM (CryptoKit). Content, preview, content hash, file URLs and bookmarks live only inside the sealed blob. The row id is bound as authenticated data so blobs cannot be swapped between rows. The content hash is never stored in clear (it would allow guessing short texts).
- S4 Storage: SQLite at `~/Library/Application Support/Hypomnix/kept.sqlite`, directory 0700, file 0600, `secure_delete=ON`. Clear columns: id, accession number, kind, capturedAt, keptAt.
- S5 Lifecycle: keep writes the row; release and remove delete it; a failed write leaves the item temporary. At launch, kept items are restored with their accession numbers and dates; rows that cannot be decrypted are skipped, kept on disk and counted (never crash).
- S6 Accession numbers: next number = highest ever assigned + 1, never reused.
- S7 File references (user decision L2): kept files store a macOS bookmark so the reference survives rename or move; on restore the current URL is resolved, stale bookmarks are refreshed, unresolvable ones keep the last known URL and are flagged missing.

## Tasks
- [x] T1 S5,S6 inline TDD — Application: KeptRepository port, HistoryStore keep/release/remove/restore with persistence, accession allocation — 1f877b2
- [x] T2 S2,S3 inline TDD — Infrastructure: Keychain key store and AES-GCM sealing of payloads — fad3795
- [x] T3 S4,S5 inline TDD — Infrastructure: SQLite repository (temp directory in tests) — d079742
- [x] T4 S7 inline TDD — Infrastructure: bookmark port and restore resolution — 7cc6d0c
- [x] T5 inline — App wiring + independent verifier (high risk: items 1, 2) — 4b3925c, fixes 37b3314

## Log
- L1 (2026-12-12) Phase 6 approved after Phase 5 merge.
- L2 (2026-12-12) User: "Seria bueno que se encuentre, si se renombra o mueve, tener esa referencia" — store bookmarks for kept file references.
- L3 (2026-12-12) Data protection keychain returns -34018 (errSecMissingEntitlement) for unsigned/ad-hoc binaries; login keychain ignores kSecAttrAccessible. User approved option 1 ("si"): prefer data protection keychain, fall back to login keychain only on -34018; log backend name.
- L4 Evidence: RED observed for T1, T2, T3 (missing types) and for verifier regressions (missingFileURLs, notRestored, save(_:bookmarks:)). T4 bookmark tests passed on first run (bookmarker landed in T3). Tests: Domain 17, Application 38, Infrastructure 25 passed. Lint clean. App build succeeded.
- L5 Independent verifier (security reviewer): S1–S4 met; blockers B1 (missing files not flagged) and B2 (stale refresh erased unresolved bookmarks) fixed in 37b3314; advisories A1 (keep before restore + INSERT OR REPLACE deleting rows), A2 (concurrent release/remove), A4 (partial scan) fixed in 37b3314. Open advisories: A3 duplicate-hash rows hidden on restore; A5 no key migration login→data protection keychain; A6 whole-row rollback/replay and unauthenticated meta high-water mark (local attacker); A7 user_version unchecked, no busy_timeout; A8 preview text keeps old file names after rename.
