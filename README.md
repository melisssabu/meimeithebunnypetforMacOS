# meimeithebunnypetforMacOS
# Mei Mei Pet for macOS

Mei Mei Pet is a lightweight, standalone macOS desktop companion. It runs entirely from local sprite artwork and does not require ChatGPT, Codex, an API key, or an internet connection.

## Features

- Transparent, borderless, always-on-top window
- Local idle, violin, wave, jump, waiting, failure, and review animations
- Stays at the position where you place it by default
- Optional horizontal wandering through the **Allow Walking** menu setting
- Sixteen-direction cursor tracking
- Drag to reposition and double-click to play the violin
- Right-click shortcut menu
- Menu bar controls for visibility, click-through mode, size, and launch at login
- Supports multiple desktop spaces and full-screen apps

## Requirements

- macOS 13 or later
- Apple Command Line Tools

The app uses native AppKit and Objective-C and has no third-party dependencies.

## Build

```bash
chmod +x scripts/build-app.sh
./scripts/build-app.sh
open build/MeiMeiPet.app
```

The main source file is `Sources/MeiMeiPet/main.m`. You can also add it to a macOS App target in Xcode if you prefer an Xcode-managed project.

## Install

1. Build the app.
2. Move `build/MeiMeiPet.app` into `/Applications`.
3. Launch the app. A rabbit icon will appear in the menu bar.
4. Select **Launch at Login** if you want Mei Mei to start when you sign in.

If macOS blocks a locally built copy on first launch, right-click the app in Finder and choose **Open**. Public distribution requires an appropriate Apple Developer ID signature and notarization.

## Controls

- Drag Mei Mei to reposition her.
- Double-click to start the violin animation.
- Right-click for **Play Violin**, **Wave**, **Jump**, and **Hide Mei Mei**.
- Use the rabbit menu bar icon for all settings.
- **Follow Cursor** controls directional gaze.
- **Allow Walking** is off by default. Enable it only when you want automatic movement.
- When **Click Through** is enabled, use the menu bar icon to turn it off again.

## Repository Layout

```text
MeiMeiPet-macOS/
├── AppResources/
│   └── Info.plist
├── Sources/
│   └── MeiMeiPet/
│       ├── main.m
│       └── Resources/
│           └── mei-mei-spritesheet.png
├── scripts/
│   └── build-app.sh
├── .gitignore
├── README.md
└── THIRD_PARTY_ASSETS.md
```

## Publishing and Licensing

Source code and character artwork must be licensed separately. This repository does not claim ownership of the underlying Mei Mei / Laufey character identity or the reference artwork used to create the bundled sprite sheet.

Non-commercial use does not automatically grant permission to redistribute copyrighted character artwork. Before making a repository public, obtain permission from the relevant rights holder or replace the bundled sprite sheet with an original character design that you are entitled to distribute.

For a private repository or personal local use, keep access limited and do not represent the character or artwork as officially licensed or endorsed.

See [THIRD_PARTY_ASSETS.md](THIRD_PARTY_ASSETS.md) for the asset notice.
