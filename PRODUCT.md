# Product

<!-- impeccable:product-schema 1 -->

## Platform

macos

> Note: Impeccable's schema lists web/ios/android/adaptive. Hypomnix is a native macOS app; apply native-platform rules (Apple HIG for macOS) wherever Impeccable references platform behavior.

## Stack

Native only: Swift, SwiftUI, AppKit, NSPasteboard, MenuBarExtra, CryptoKit (AES-GCM), Keychain Services, SQLite (kept items only), SMAppService, Swift Concurrency. No Electron, Tauri, React, embedded web views, or hybrid tech.

## Users

Anyone who uses a Mac — not a technical niche. They copy text, images, and files throughout the day and occasionally need something they copied a few minutes ago. They expect the app to stay out of the way, be understandable without explanation, and never surprise them with what it remembers.

## Product Purpose

Hypomnix is a clipboard manager that lives in the macOS menu bar. Everything copied is temporary by default (RAM only, gone on quit, termination, or restart). The user explicitly marks an item to keep it; kept items persist locally, encrypted, and survive restarts.

Success: users trust it with everything they copy because it forgets by default, and they reach past items faster than re-finding them.

Tagline: "Your memory, within reach."

## Positioning

Remembering is a user decision, not a default behavior. Temporary memory never touches persistent storage; only explicitly kept items are written, encrypted, to disk. Fully local: no accounts, no cloud sync, no telemetry, clipboard content never leaves the machine and is never logged.

## Operating Context

Invoked many times a day from the menu bar, usually mid-task in another app. Quick glance, pick, re-copy, return to work. Settings opened rarely, in a separate native window.

## Capabilities and Constraints

- History capacity default 25, user-configurable. Kept items count toward capacity but are never auto-removed. When full, remove the oldest temporary item first. If kept items exceed the limit, keep all of them and drop temporaries; inform the user when no room remains for temporary items.
- Content: plain text, rich text, HTML, PNG/JPEG/TIFF images, Finder file references, other native formats when reasonable. File items store references only, never file contents.
- Menu: header with identity and settings access; latest six items up front; scrollable rest; preview, content-type indicator, copy time, kept indicator; actions: re-copy, keep, unkeep, delete; empty and interaction states. Empty-state reference copy: "Your memory is waiting."
- Settings window sections: General, History, Content, Privacy & Security, About.
- Must respect macOS privacy controls and permission prompts; never circumvent them.
- Must not capture its own pasteboard writes; avoid duplicates; honor concealed/transient pasteboard markers.
- Distribution: GitHub Releases with SHA-256, built by GitHub Actions, Hardened Runtime; ad-hoc signed and not notarized until there is a Developer ID; in-app updates with Sparkle 2, asked on the second launch; no Homebrew cask (decided 2026-12-12). Bundle id `dev.yesidhernandez.Hypomnix`.
- Minimum macOS: 26 (decided 2026-12-12).
- App Sandbox: off; Hardened Runtime only (decided 2026-12-12).

## Brand Commitments

- Name: Hypomnix (from hypomnēmata — Greek personal notebooks for deliberately keeping what is worth remembering).
- Tagline: "Your memory, within reach."
- Conceptual inspiration: Greek mythology (Mnemosyne, Athena, hypomnēmata, treasuries, scrolls, marble, classical architecture) — subtle, modern, functional; never a fantasy-game or literal depiction.
- Must not use the generic clipboard icon as the primary identity.
- Must feel native to macOS, minimal, sophisticated, discreet; work in light and dark appearance.
- User-proposed starting palette to explore (not yet locked): night/deep blue, ivory/marble tones, antique gold/bronze, terracotta and violet used sparingly.

## Evidence on Hand

None yet: no assets, logo, screenshots, or user research. Do not fabricate testimonials, metrics, or benchmarks.

## Product Principles

1. Forgetting is the default; remembering is a deliberate act.
2. Local and private by construction, not by setting.
3. Discreet: fast in, fast out, never in the way.
4. Native first: behave like it always shipped with macOS.

## Accessibility & Inclusion

Full keyboard navigation, VoiceOver labels, sufficient contrast in light and dark, and respect for Reduce Motion and Reduce Transparency.
