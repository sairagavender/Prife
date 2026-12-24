#!/bin/zsh
set -eu
cd "$(dirname "$0")"
mkdir -p .build/cache .build/Trial.app/Contents/{MacOS,Resources}
cp Assets/Gallery/*.jpg Assets/Vermeer.jpg Assets/Fragonard.jpg Assets/eff_large_wordlist.txt .build/Trial.app/Contents/Resources/
sed '/^@main struct Prife:/,$d' Sources/App.swift > .build/AppSupport.swift
files=(Sources/*.swift)
swiftc -j 3 -module-cache-path .build/cache -target "$(uname -m)-apple-macos14.0" -parse-as-library ${files:#Sources/App.swift} .build/AppSupport.swift Tests/Integration.swift Tests/FilingAndWriting.swift -o .build/Trial.app/Contents/MacOS/Trial
.build/Trial.app/Contents/MacOS/Trial
