<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/menu-dark.png">
  <img src="docs/images/menu-light.png" width="340" alt="The Hypomnix menu: recent copies on the table, two of them kept with their H numbers">
</picture>

# Hypomnix

**Your memory, within reach.**

A clipboard manager for the Mac menu bar that forgets by default<br>and keeps only what you ask it to keep.

[Download](https://github.com/yxd99/hypomnix/releases/latest) · [What it remembers](#what-it-remembers) · [Install](#install) · [Build it yourself](#build-it-yourself)

</div>

---

You copied it ten minutes ago. A code, a link, a paragraph, a screenshot. Now it's gone, buried under the next three things you copied.

Hypomnix sits in your menu bar and holds on to the last things you copied, so you can pick one and paste it again. That's it. No account, no sync, no window that wants your attention.

## What it remembers

Everything you copy lands **on the table**: a short, temporary list that lives in memory only. Quit the app, restart the Mac, and the table is clean.

When something is worth more than a few minutes, you **keep** it (<kbd>⌘K</kbd>). A kept item gets a number, like `H·0012`, and is written to disk, encrypted, so it survives restarts. When you no longer need it, you **release** it and it goes back to being temporary.

| | On the table | Kept |
|---|---|---|
| Lives in | Memory only | Your Mac's disk, encrypted with AES-GCM |
| Survives a restart | No | Yes |
| Key stored in | n/a | Your Keychain, never synced |
| Leaves your Mac | Never | Never |

Text, links, rich text, images and Finder files are all welcome. For files, Hypomnix remembers where the file is, never its contents.

## Promises

- **Nothing you copy goes over the network.** The only connection Hypomnix ever makes is to ask GitHub whether a newer version exists, and only if you said yes to that.
- **Nothing you copy is logged.** Logs carry kinds and counts, never content.
- **Passwords stay out.** Apps that mark a copy as concealed or transient (password managers do) are respected: those copies are never captured.
- **macOS stays in charge.** Hypomnix follows the system's clipboard privacy setting and never works around it.

## Use it from the keyboard

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/preview-dark.png">
  <img src="docs/images/preview-light.png" width="300" align="right" alt="Preview of a kept item">
</picture>

| Key | Does |
|---|---|
| <kbd>↑</kbd> <kbd>↓</kbd> | Move through the list |
| <kbd>↩</kbd> | Copy the selected item again |
| <kbd>Space</kbd> | Preview it |
| <kbd>⌘K</kbd> | Keep or release it |
| <kbd>⌘1</kbd> / <kbd>⌘0</kbd> | Show only kept items / show everything |
| <kbd>⌘,</kbd> | Settings |
| <kbd>Esc</kbd> | Back, or close |

Every control also has a VoiceOver label, and the app follows Reduce Motion, Reduce Transparency and Increase Contrast.

<br clear="right">

## Install

You need **macOS 26 or later** on an **Apple silicon** Mac.

1. Download `Hypomnix-x.y.z.zip` from the [latest release](https://github.com/yxd99/hypomnix/releases/latest).
2. Optional, but a good habit: check it is the file that was published.
   ```bash
   shasum -a 256 -c Hypomnix-x.y.z.zip.sha256
   ```
3. Unzip it and drag **Hypomnix** into **Applications**.
4. Open it. macOS will refuse the first time, because the app isn't notarized by Apple yet (that needs a paid developer membership). Go to **System Settings › Privacy & Security**, scroll to the bottom and click **Open Anyway**. You only do this once.

Look for the H in your menu bar.

### Updates

On the second launch Hypomnix asks whether it may check for updates. Say yes and it checks once a day; say no and it never will. Either way, **Settings › General › Check for Updates…** is there when you want it. Every update is signed, and Hypomnix refuses one whose signature doesn't match.

After an update, macOS may ask once whether Hypomnix can use its key in your Keychain. Choose **Always Allow**: that key is what unlocks your kept items.

## Build it yourself

Prefer to compile it? You'll need Xcode 27 and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
git clone https://github.com/yxd99/hypomnix.git
cd hypomnix
xcodegen generate
xcodebuild -project Hypomnix.xcodeproj -scheme Hypomnix -configuration Release \
  -derivedDataPath build build
open build/Build/Products/Release/Hypomnix.app
```

Working on the code? Run the tests with `swift test --package-path Packages/HypomnixKit`. The project notes live in [CLAUDE.md](CLAUDE.md), the product decisions in [PRODUCT.md](PRODUCT.md), the approved design in [design/proposal.html](design/proposal.html), and the release process in [docs/RELEASING.md](docs/RELEASING.md). Security reports: [SECURITY.md](SECURITY.md).

## Why "Hypomnix"?

In ancient Greece, *hypomnēmata* were personal notebooks: not everything, just what someone chose to write down and keep. That's the whole idea.

## License

[PolyForm Noncommercial 1.0.0](LICENSE.md). Use it, change it, share it, for anything that isn't commercial. Selling it is not allowed. The source is public, but this is a source-available license, not an OSI-approved open source one.
