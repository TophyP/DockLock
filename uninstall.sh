#!/bin/zsh
# Stops DockLock and removes everything install.sh put outside this folder.
launchctl bootout "gui/$UID/local.docklock" 2>/dev/null
rm -f "$HOME/Library/LaunchAgents/local.docklock.plist" "$HOME/Library/Logs/DockLock.log"
rm -rf "$HOME/Applications/DockLock.app"
echo "DockLock removed. You can also delete its entry under Privacy & Security > Accessibility."
