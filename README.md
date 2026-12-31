# DockLock

Keeps the macOS Dock on your main display, so it no longer jumps to another monitor when your pointer touches the bottom of the screen.

Requires macOS 13 or later. Built for Apple silicon and Intel Macs.

## Install

1. Open `DockLock.dmg` and drag **DockLock** to **Applications**.
2. Open DockLock from Applications. macOS will block it the first time because it isn't notarized by Apple.
3. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to DockLock.
4. Follow the welcome message, then turn on **DockLock** under **Accessibility**.

## Use

Click the lock icon in the menu bar to pause DockLock, choose whether it starts at login, or quit.

The Dock stays on the display set as main in **System Settings → Displays**. The Dock must be at the bottom of the screen.

## Uninstall

Turn off **Start at Login** in the menu, quit DockLock, and move it to the Trash.

## Build

Run `./scripts/build.sh` with Apple's Command Line Tools installed. The disk image is written to `build/`.
