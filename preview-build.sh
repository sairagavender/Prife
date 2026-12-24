#!/bin/zsh
set -eu
cd "$(dirname "$0")"
target=".build/PrifePreview.app/Contents"
mkdir -p .build/cache "$target/MacOS" "$target/Resources"
sed 's/>life\.prife\.mac</>life.prife.mac.previewboard</g; s/>Prife</>PrifePreview</g' Assets/Info.plist > "$target/Info.plist"
sed 's@static let shared=Store()@static let shared=Store(url:URL.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".trial"))@' Sources/Store.swift > .build/PreviewStore.swift
sed 's/Window("Prife",id:/Window("Prife Preview",id:/;s/^        NSApp.activate(ignoringOtherApps:true)$/        Store.shared.explore();NSApp.activate(ignoringOtherApps:true)/' Sources/App.swift > .build/PreviewApp.swift
# Refuse to build a preview if the app's startup code has changed.
grep -Fq 'static let shared=Store(url:URL.temporaryDirectory' .build/PreviewStore.swift
grep -Fq 'Store.shared.explore();NSApp.activate' .build/PreviewApp.swift
grep -Fq '>life.prife.mac.previewboard<' "$target/Info.plist"
files=(Sources/*.swift)
files=(${files:#Sources/App.swift})
swiftc -j 3 -module-cache-path .build/cache -target "$(uname -m)-apple-macos14.0" -parse-as-library ${files:#Sources/Store.swift} .build/PreviewStore.swift .build/PreviewApp.swift -o "$target/MacOS/PrifePreview"
cp Prife.app/Contents/Resources/* "$target/Resources/"
zsh sign-local.sh .build/PrifePreview.app
