#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

VERSION="${VERSION:-1.0.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
ARCHS="${ARCHS:-$(uname -m)}"

if ! [[ "$VERSION" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
    echo "VERSION inválida: $VERSION (use apenas números e pontos)" >&2
    exit 1
fi
if ! [[ "$BUILD_NUMBER" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
    echo "BUILD_NUMBER inválido: $BUILD_NUMBER (use apenas números e pontos)" >&2
    exit 1
fi

APP=FaxinaMac.app
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
BINARIOS=()
for ARCH in $ARCHS; do
    SAIDA="$TMP/FaxinaMac-$ARCH"
    if [ "$ARCH" = "$(uname -m)" ]; then
        swiftc -O -parse-as-library Sources/*.swift -o "$SAIDA"
    else
        swiftc -O -parse-as-library -target "$ARCH-apple-macos14.0" Sources/*.swift -o "$SAIDA"
    fi
    BINARIOS+=("$SAIDA")
done
if [ "${#BINARIOS[@]}" -gt 1 ]; then
    lipo -create "${BINARIOS[@]}" -output "$APP/Contents/MacOS/FaxinaMac"
else
    cp "${BINARIOS[0]}" "$APP/Contents/MacOS/FaxinaMac"
fi

mkdir -p "$APP/Contents/Resources"
cp -R Resources/Fonts "$APP/Contents/Resources/Fonts"
ICONSET=$(mktemp -d)/AppIcon.iconset
swift tools/gerar-icone.swift "$ICONSET"
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>FaxinaMac</string>
<key>CFBundleIdentifier</key><string>local.glauber.faxinamac</string>
<key>CFBundleExecutable</key><string>FaxinaMac</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>${VERSION}</string>
<key>CFBundleVersion</key><string>${BUILD_NUMBER}</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>ATSApplicationFontsPath</key><string>Fonts</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PL
codesign --force -s - "$APP"
echo "OK: $PWD/$APP"
