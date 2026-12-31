#!/bin/zsh
# Builds build/DockLock.app (Apple silicon + Intel) and build/DockLock.dmg.
# Set SIGN_IDENTITY to a Developer ID certificate to sign for distribution.
set -euo pipefail
cd "${0:A:h}/.."
rm -rf build
app=build/dmg/DockLock.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"

pids=()
for arch in arm64 x86_64; do
  swiftc -O -swift-version 5 -target $arch-apple-macosx13.0 Sources/*.swift -o build/DockLock-$arch & pids+=($!)
done
{ swiftc scripts/icon.swift -o build/icon && build/icon build/DockLock.iconset &&
  iconutil -c icns build/DockLock.iconset -o "$app/Contents/Resources/DockLock.icns" } & pids+=($!)
for p in $pids; do wait $p; done

lipo -create build/DockLock-arm64 build/DockLock-x86_64 -output "$app/Contents/MacOS/DockLock"
"$app/Contents/MacOS/DockLock" --self-test
cp Info.plist "$app/Contents/Info.plist"
codesign --force --options runtime --sign "${SIGN_IDENTITY:--}" "$app"
codesign --verify --strict "$app"
ln -s /Applications build/dmg/Applications
hdiutil create -quiet -volname DockLock -srcfolder build/dmg -format UDZO build/DockLock.dmg
echo "Built build/DockLock.dmg"
