# DockLock

Keeps the macOS Dock on your main display, so it no longer jumps to another monitor when your pointer touches the bottom of the screen.

**[Download DockLock](https://github.com/TophyP/DockLock/releases/latest/download/DockLock.dmg)**

Built for macOS 13 or later on Apple silicon and Intel Macs. So far it has only been tested on macOS 27.3 with Apple silicon.

## Install

1. [Download `DockLock.dmg`](https://github.com/TophyP/DockLock/releases/latest/download/DockLock.dmg), open it, and drag **DockLock** to **Applications**.
2. Open DockLock from Applications. macOS will block it the first time because it isn't notarized by Apple.
3. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to DockLock.
4. Follow the welcome message, then turn on **DockLock** under **Accessibility**.

## Use

Click the lock icon in the menu bar to pause DockLock, choose whether it starts at login, or quit.

The Dock stays on the display set as main in **System Settings → Displays**. The Dock must be at the bottom of the screen.

## Troubleshooting

- **The Dock still moves:** click the menu bar icon and check that it says the Dock is locked. If it asks for permission, choose **Open Accessibility Settings…** and turn on DockLock.
- **It stopped working after an update:** turn on DockLock under **Accessibility** again. If it already looks on, remove it from the list with **−** and reopen DockLock.
- **Something else:** [open an issue](https://github.com/TophyP/DockLock/issues).

## Uninstall

Turn off **Start at Login** in the menu, quit DockLock, and move it to the Trash.

## Build

Run `./scripts/build.sh` with Apple's Command Line Tools installed. The disk image is written to `build/`.
