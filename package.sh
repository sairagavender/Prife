#!/bin/zsh
# Build the release from source in a clean directory. No vault, tests, or local app are copied.
set -euo pipefail
cd "${0:A:h}"
project=$PWD
mkdir -p dist .build/cache
work=$(mktemp -d "${TMPDIR:-/tmp}/prife-release.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
version=$(plutil -extract CFBundleShortVersionString raw Assets/Info.plist)
minimum=$(plutil -extract LSMinimumSystemVersion raw Assets/Info.plist)
name="Prife-$version-macOS-universal.pkg"
export COPYFILE_DISABLE=1
mkdir -p "$work"/{Sources,.build,root,packages,Prife.app/Contents/MacOS,Prife.app/Contents/Resources}
cp Sources/*.swift "$work/Sources/"
cp Assets/Info.plist "$work/Prife.app/Contents/"
cp Assets/{Credits.rtf,eff_large_wordlist.txt,Vermeer.jpg,Fragonard.jpg} "$work/Prife.app/Contents/Resources/"
cp Assets/Gallery/{11130,11227,435809,436005,436528,436534,436535,45434,Water,Wood}.jpg "$work/Prife.app/Contents/Resources/"
cd "$work"
swift -module-cache-path "$project/.build/cache" "$project/Assets/Icon.swift"
for arch in arm64 x86_64; do
    echo "Compiling Prife $version ($arch)"
    swiftc -O -j 3 -module-cache-path "$project/.build/cache" -target "$arch-apple-macos$minimum" \
        -parse-as-library Sources/*.swift -o ".build/Prife-$arch"
done
lipo -create .build/Prife-arm64 .build/Prife-x86_64 -output Prife.app/Contents/MacOS/Prife
codesign --force --sign - Prife.app
codesign --verify --strict Prife.app
mv Prife.app root/
pkgbuild --analyze --root root components.plist
plutil -replace 0.BundleIsRelocatable -bool NO components.plist
plutil -replace 0.BundleOverwriteAction -string upgrade components.plist
pkgbuild --root root --component-plist components.plist --identifier life.prife.mac.pkg \
    --version "$version" --install-location /Applications --ownership recommended packages/Prife.pkg
cat > Distribution.xml <<XML
<?xml version="1.0" encoding="utf-8"?>
<installer-gui-script minSpecVersion="2">
  <title>Prife $version</title>
  <options customize="never" require-scripts="false" hostArchitectures="arm64,x86_64"/>
  <domains enable_anywhere="false" enable_currentUserHome="false" enable_localSystem="true"/>
  <volume-check><allowed-os-versions><os-version min="$minimum"/></allowed-os-versions></volume-check>
  <choices-outline><line choice="prife"/></choices-outline>
  <choice id="prife" visible="false" title="Prife"><pkg-ref id="life.prife.mac.pkg"/></choice>
  <pkg-ref id="life.prife.mac.pkg" version="$version" onConclusion="none">Prife.pkg</pkg-ref>
</installer-gui-script>
XML
productbuild --distribution Distribution.xml --package-path packages "$name"
pkgutil --expand-full "$name" expanded
app=expanded/Prife.pkg/Payload/Prife.app
codesign --verify --strict "$app"
lipo "$app/Contents/MacOS/Prife" -verify_arch arm64 x86_64
diff -qr root/Prife.app "$app"
test ! -e expanded/Prife.pkg/Scripts
test "$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")" = "$version"
test "$(xmllint --xpath 'string(/pkg-info/@install-location)' expanded/Prife.pkg/PackageInfo)" = /Applications
shasum -a 256 "$name" > "$name.sha256"
cp "$name" "$name.sha256" "$project/dist/"
echo "Verified dist/$name and checksum. The installer is unsigned and unnotarized."
