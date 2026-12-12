#!/bin/bash
# Installs the build and lint tools at pinned versions, each checked against its SHA-256.
# CI runs it instead of `brew install`, so a tool update never lands unreviewed.
# Usage: scripts/install-tools.sh <dir> [tool...]   (tools: xcodegen swiftlint swiftformat gitleaks)
# Prints the directories to add to PATH, one per line. Apple silicon only.
set -euo pipefail

dest="$1"
shift
mkdir -p "$dest"

fetch() { # name url sha256
  local file
  file="$dest/$(basename "$2")"
  curl --fail --silent --show-error --location --output "$file" "$2"
  echo "$3  $file" | shasum -a 256 --check --status || {
    echo "checksum mismatch for $1" >&2
    exit 1
  }
  echo "$file"
}

for tool in "$@"; do
  case "$tool" in
  xcodegen)
    file=$(fetch xcodegen https://github.com/yonaskolb/XcodeGen/releases/download/2.49.1/xcodegen.zip \
      85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b)
    unzip -q -o "$file" -d "$dest"
    echo "$dest/xcodegen/bin"
    ;;
  swiftlint)
    file=$(fetch swiftlint https://github.com/realm/SwiftLint/releases/download/0.65.1/portable_swiftlint.zip \
      c1e429b0599cf1b516f369a2d9ec04eaf0e436f3c12b637df8851fa52ff694d0)
    unzip -q -o "$file" swiftlint -d "$dest/bin"
    echo "$dest/bin"
    ;;
  swiftformat)
    file=$(fetch swiftformat https://github.com/nicklockwood/SwiftFormat/releases/download/0.64.8/swiftformat.zip \
      0e72c4bbd35c795723fcb1d9baf672eecac1a9569fed1bd8afc2f79f0c0ce67b)
    unzip -q -o "$file" swiftformat -d "$dest/bin"
    echo "$dest/bin"
    ;;
  gitleaks)
    file=$(fetch gitleaks https://github.com/gitleaks/gitleaks/releases/download/v8.30.1/gitleaks_8.30.1_darwin_arm64.tar.gz \
      b40ab0ae55c505963e365f271a8d3846efbc170aa17f2607f13df610a9aeb6a5)
    mkdir -p "$dest/bin"
    tar -xzf "$file" -C "$dest/bin" gitleaks
    echo "$dest/bin"
    ;;
  *)
    echo "unknown tool: $tool" >&2
    exit 1
    ;;
  esac
done | sort -u
