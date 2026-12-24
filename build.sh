#!/bin/zsh
set -eu
cd "$(dirname "$0")"
mkdir -p .build/cache Prife.app/Contents/{MacOS,Resources}
swiftc -j 3 -module-cache-path .build/cache -target "$(uname -m)-apple-macos14.0" -parse-as-library Sources/*.swift -o .build/Prife
swift -module-cache-path .build/cache Assets/Icon.swift
cp Assets/Info.plist Prife.app/Contents/
cp Assets/Gallery/*.jpg Assets/Vermeer.jpg Assets/Fragonard.jpg Assets/eff_large_wordlist.txt Assets/Credits.rtf Prife.app/Contents/Resources/
cp .build/Prife Prife.app/Contents/MacOS/
zsh sign-local.sh Prife.app
