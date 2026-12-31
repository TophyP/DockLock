#!/bin/zsh
# Builds DockLock.app, installs it to ~/Applications and starts it at login.
# Note: rebuilding changed code means re-granting Accessibility permission.
set -euo pipefail
cd "${0:A:h}"
label=local.docklock
app="$HOME/Applications/DockLock.app"
plist="$HOME/Library/LaunchAgents/$label.plist"
log="$HOME/Library/Logs/DockLock.log"

mkdir -p build "$app/Contents/MacOS" "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
swiftc -O -swift-version 5 Sources/*.swift -o build/DockLock
build/DockLock --self-test

launchctl bootout "gui/$UID/$label" 2>/dev/null || true
cp build/DockLock "$app/Contents/MacOS/DockLock"
cat > "$app/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$label</string>
<key>CFBundleName</key><string>DockLock</string>
<key>CFBundleExecutable</key><string>DockLock</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
codesign --force --sign - "$app"
cat > "$plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>$label</string>
<key>ProgramArguments</key><array><string>$app/Contents/MacOS/DockLock</string></array>
<key>RunAtLoad</key><true/>
<key>KeepAlive</key><true/>
<key>ProcessType</key><string>Interactive</string>
<key>StandardErrorPath</key><string>$log</string>
</dict></plist>
P
plutil -lint "$plist" "$app/Contents/Info.plist"
for i in 1 2 3 4 5; do launchctl bootstrap "gui/$UID" "$plist" && break; sleep 1; done
launchctl print "gui/$UID/$label" >/dev/null
echo "DockLock is running."
