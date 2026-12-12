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
- [ ] T1 S1: security audit with the security-audit skill, findings recorded in Log. delegated (mapping trigger: whole-codebase read)
- [ ] T2 S2: fix serious findings. inline
- [ ] T3 S3: A3. inline
- [ ] T4 S4: A5 key migration (high risk: stored data, Keychain; independent verifier). inline
- [ ] T5 S5: A6. inline (high risk: security)
- [ ] T6 S6: A7. inline
- [ ] T7 S7: A8. inline
- [ ] T8 S8: re-copied kept order. inline
- [ ] T9 S9: multi-file re-copy. inline
- [ ] T10 S10: Instruments measurements. inline
- [ ] T11 S11: optimizations justified by T10. inline
- [ ] T12 S12: manual checklist doc. inline

## Log
- L1 2026-12-12 user: "comienza la fase 9"
- L2 2026-12-12 user: "Si, metamos todo de una vez que sea alcance de la fase 9" (all carried-over items of phases 6 and 7 are in scope).
