#!/bin/sh
# make_app.sh
# Faro for macOS: how much of your Claude plan is left, on every computer you use.
#
# Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
# Date: December 14, 2026
# SPDX-License-Identifier: GPL-2.0-only
#
# Builds out/Faro.app (for Apple silicon and Intel when Xcode can build both, otherwise for
# this Mac), signs it ad hoc, and packs out/Faro-<version>-macOS.zip, the file the updater
# downloads. The version is read from Sources/FaroCore/Version.swift. The zip is then signed
# with the author's key (tools/release_sign of the author's computers) as <zip>.sig.
set -eu
cd "$(dirname "$0")/.."

VERSION=$(sed -n 's/.*static let string = "\(.*\)".*/\1/p' Sources/FaroCore/Version.swift)
[ -n "$VERSION" ] || { echo "no version in Version.swift" >&2; exit 1; }
APP=out/Faro.app

# the folder of the product is asked to swift build: it moved between versions of Xcode
# (.build/apple/Products/Release, then .build/out/Products/Release)
if swift build -c release --arch arm64 --arch x86_64 >/dev/null 2>&1; then
    BIN=$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/Faro
else
    swift build -c release
    BIN=$(swift build -c release --show-bin-path)/Faro
fi
[ -x "$BIN" ] || { echo "no Faro at $BIN" >&2; exit 1; }

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Faro"
sed "s/@VERSION@/$VERSION/g" packaging/Info.plist.in > "$APP/Contents/Info.plist"
cp assets/icons/faro-*.png "$APP/Contents/Resources/"

# the app icon, from the blue icon
ICONSET=out/Faro.iconset
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
for s in 16 32 128 256; do
    sips -z $s $s assets/icons/faro-blue.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
    d=$((s * 2))
    sips -z $d $d assets/icons/faro-blue.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/Faro.icns"
rm -rf "$ICONSET"

codesign --force --sign - --timestamp=none "$APP"
codesign --verify "$APP"
"$APP/Contents/MacOS/Faro" --selftest >/dev/null

ZIP="out/Faro-$VERSION-macOS.zip"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
echo "built $APP and $ZIP"
