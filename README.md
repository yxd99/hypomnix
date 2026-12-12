# Hypomnix

> Your memory, within reach.

A native macOS menu bar clipboard manager. Everything you copy is temporary and lives only in memory; items you explicitly keep are stored locally, encrypted. No accounts, no cloud, no telemetry.

- Product truth: [PRODUCT.md](PRODUCT.md)
- Approved design proposal: [design/proposal.html](design/proposal.html)

## Requirements

- macOS 26 or later
- Xcode 27 or later, [XcodeGen](https://github.com/yonaskolb/XcodeGen)

## Development

```bash
xcodegen generate                         # creates Hypomnix.xcodeproj
swift test --package-path Packages/HypomnixKit
```

## License

[PolyForm Noncommercial 1.0.0](LICENSE.md). The source is public: you may use, change and share Hypomnix for any noncommercial purpose, but you may not sell it. This is a source-available license, not an OSI-approved open source license.
