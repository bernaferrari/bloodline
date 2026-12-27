#!/bin/sh
# Build an isolated local app. Do not register URLs, install or replace Git Lizard.
set -eu
cd "$(dirname "$0")/.."
[ "$(uname -sm)" = 'Darwin arm64' ] || { echo "Requires an Apple silicon Mac" >&2; exit 2; }
version=$(cat VERSION)
app="out/Bloodline.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
blood build -o "$app/Contents/MacOS/lizard"
blood build lizard.cli.main -o "$app/Contents/MacOS/gg"
# A previous local build may contain obsolete native helper programs.
rm -f "$app/Contents/MacOS/lizard-summary" "$app/Contents/MacOS/lizard-askpass"
cp -f ../LICENSE "$app/Contents/Resources/LICENSE"
iconset=$(mktemp -d)/Bloodline.iconset
mkdir -p "$iconset"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" assets/bloodline.png --out "$iconset/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z "$double" "$double" assets/bloodline.png --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$app/Contents/Resources/Bloodline.icns"
rm -rf "$iconset"
rmdir "$(dirname "$iconset")"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>lizard</string>
<key>CFBundleIdentifier</key><string>com.gitlizard.blood.preview</string>
<key>CFBundleName</key><string>Bloodline</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>Bloodline</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>5</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSDocumentsFolderUsageDescription</key><string>Bloodline uses Git to read history and changes in repositories you open in Documents.</string>
<key>NSDesktopFolderUsageDescription</key><string>Bloodline uses Git to read history and changes in repositories you open on the Desktop.</string>
<key>NSDownloadsFolderUsageDescription</key><string>Bloodline uses Git to read history and changes in repositories you open in Downloads.</string>
</dict></plist>
PLIST
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "$PWD/$app"
