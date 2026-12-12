# Security Policy

Hypomnix handles clipboard content, which can include passwords, tokens and personal data. Security reports are taken seriously.

## Reporting a vulnerability

Please do not open a public issue. Report privately through GitHub's **Security → Report a vulnerability** form on this repository, or contact the maintainer directly through their GitHub profile.

Include the affected version, macOS version, steps to reproduce, and the impact you observed. Never include real clipboard contents or real secrets in a report; use synthetic data.

## Security model (summary)

- Temporary items live only in memory and are never written to disk.
- Kept items are encrypted with AES-GCM; the key is stored in the macOS Keychain and never leaves the device.
- No network access, telemetry, accounts or sync.
- Clipboard content is never written to logs.
- Items marked concealed or transient by other apps (for example password managers) are not captured.

## Supported versions

Only the latest released version receives security fixes.
