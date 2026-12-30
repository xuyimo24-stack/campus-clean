#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"
APP="dist/Campus Clean.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/AppIcon.iconset
nice -n 15 swiftc -target "$(uname -m)-apple-macosx14.0" -swift-version 5 -parse-as-library Sources/Core.swift Sources/App.swift -o "$APP/Contents/MacOS/DiskCare" -framework SwiftUI -framework AppKit 2>build/compiler.log
nice -n 15 swift Sources/Icon.swift build/icon.png
for n in 16 32 128 256 512; do
  sips -z $n $n build/icon.png --out "build/AppIcon.iconset/icon_${n}x${n}.png" >/dev/null
  d=$((n*2))
  sips -z $d $d build/icon.png --out "build/AppIcon.iconset/icon_${n}x${n}@2x.png" >/dev/null
done
iconutil -c icns build/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleDisplayName</key><string>Campus Clean</string>
<key>CFBundleName</key><string>Campus Clean</string>
<key>CFBundleExecutable</key><string>DiskCare</string>
<key>CFBundleIdentifier</key><string>org.campusclean.diskcare.mac</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSDocumentsFolderUsageDescription</key><string>仅当你选择扫描文稿时计算本地文件大小。</string>
<key>NSDesktopFolderUsageDescription</key><string>仅当你选择扫描桌面时计算本地文件大小。</string>
<key>NSDownloadsFolderUsageDescription</key><string>仅当你选择扫描下载时计算本地文件大小。</string>
</dict></plist>
PLIST
xattr -cr "$APP"
codesign --force --sign - "$APP"
codesign --verify --deep --strict "$APP"
echo "$PWD/$APP"
