#!/bin/zsh
# Builds build/LumaFollow.app
set -e
cd "${0:A:h}"
swift build -c release
APP=build/LumaFollow.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/LumaFollow "$APP/Contents/MacOS/"
cat > "$APP/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>io.github.musatenekeci.lumafollow</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleName</key><string>LumaFollow</string>
<key>CFBundleExecutable</key><string>LumaFollow</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
codesign --force --sign - "$APP"
echo "Built: $PWD/$APP"
