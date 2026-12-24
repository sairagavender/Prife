#!/bin/zsh
# A file provider can add FinderInfo to a bundle in Documents while codesign
# runs. Sign a clean copy on a local volume, then publish its signed contents.
set -eu
cd "$(dirname "$0")"
case "$1" in
    Prife.app|.build/PrifePreview.app) ;;
    *) exit 2 ;;
esac
staging="$(mktemp -d "${TMPDIR:-/tmp}/prife-sign.XXXXXXXX")"
bundle="$staging/${1:t}"
trap 'rm -rf -- "$staging"' EXIT
ditto --noextattr --norsrc "$1" "$bundle"
codesign --force --sign - "$bundle"
codesign --verify --strict "$bundle"
ditto --noextattr --norsrc "$bundle" "$1"
ditto --noextattr --norsrc "$1" "$staging/check.app"
codesign --verify --strict "$staging/check.app"
