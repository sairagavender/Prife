# Build Prife

[Back to Prife](../README.md) · [Installer guide](INSTALL.md)

Prife uses SwiftUI, AppKit and macOS system frameworks. There are no Swift package dependencies. The deployment target is macOS 14. This release was built with Apple Swift 6.3.3 and the macOS 26.5 SDK on Apple silicon.

## Build a local copy

Install Apple’s command line developer tools if needed with `xcode-select --install`. Use a local working directory outside a synced folder. Access to this repository is required to clone it. If you already have the release source archive, extract it, enter that folder and start with `./build.sh`.

```sh
git clone --branch v0.5.1 https://github.com/sairagavender/Prife.git
cd Prife
./build.sh
codesign --verify --strict Prife.app
```

The script compiles for the current architecture, renders the icon, copies the resources and ad-hoc signs the app. For normal use, quit any existing Prife session and move the app to your Applications folder. The local build shares its vault location with the installed release. Avoid opening both at once.

## Test without a personal vault

Run these commands after the local build.

```sh
./test.sh
./integration.sh
```

The first suite exercises vault round trips, wrong keys, inactivity, timetables, memory selection, themes and layouts. The integration suite uses AppKit and disposable data for folder actions, imports, formatting, gallery images and key rotation. It needs a logged-in Mac session. A legacy vault compatibility check runs only when its optional test fixture is available locally.

To explore the UI with a separate bundle identifier and temporary storage, run `./preview-build.sh` followed by `open .build/PrifePreview.app`. Use sample data only. Keep the preview separate from production builds.

## Build the universal installer

```sh
./package.sh
cd dist
shasum -a 256 -c Prife-0.5.1-macOS-universal.pkg.sha256
```

The packaging script reads the app version and minimum OS from `Assets/Info.plist`. It compiles optimized arm64 and x86_64 executables in a clean temporary directory, combines them with `lipo`, signs the app ad hoc and builds a flat package for `/Applications`. It expands the completed installer, compares its payload with the staged app, verifies both architectures, checks the app signature and writes a SHA-256 file. It does not install or launch the app.

The package has no Developer ID Installer signature or notarization. The ad-hoc signature on the app does not authenticate a publisher. See [Apple’s notarization documentation](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) before wider distribution.

## Source map

| Area | Files in Sources |
| --- | --- |
| App lifecycle and preferences | App.swift, Store.swift, Options.swift |
| Vault, key entry and lock screen | Vault.swift, Keys.swift, Gate.swift, Privacy.swift |
| Navigation, folders and pages | Workspace.swift, Model.swift, Filing.swift, Editor.swift |
| Rich text and highlights | Writing.swift, Formatting.swift, Review.swift |
| Board layout and interactions | Layout.swift, BoardView.swift, BoardTools.swift |
| Themes and artwork | Atmosphere.swift, Interface.swift, Themes.swift, ThemePhotos.swift, Art.swift |

Keep personal vaults, key files, exports, signing identities and build output out of Git. The release package and checksum belong in GitHub Releases.
