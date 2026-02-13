> **Note:** This project is vibe-coded. ✨

# FnToggle

Instantly toggle macOS between **media keys** (brightness, volume, etc.) and **standard function keys** (F1, F2, …) — with immediate effect, no logout required.

## Why?

The usual `defaults write -g com.apple.keyboard.fnState -bool true` only writes to a plist file. It doesn't actually apply until you log out or reboot. **FnToggle** talks directly to the keyboard driver via IOKit's `IOHIDSetParameter`, so the change takes effect immediately.

## What's Included

| Tool | Description |
|------|-------------|
| `fntoggle` | CLI tool — run from Terminal or bind to a keyboard shortcut |
| `FnToggleBar.app` | Menu bar app — click the icon to toggle, lives in the menu bar |

## Quick Start

### Build

```bash
make all        # Builds both CLI tool and menu bar app
```

### CLI Usage

```bash
fntoggle            # Auto-toggle between modes
fntoggle on         # Force standard function keys (F1 = F1)
fntoggle off        # Force media keys (F1 = brightness)
fntoggle status     # Show current mode
```

### Menu Bar App

```bash
open /Applications/FnToggleBar.app
```

Or search **"FnToggleBar"** in Spotlight. The app appears as a keyboard icon in the menu bar:
- Click → **Toggle Fn Mode** to switch
- Current mode is shown in the dropdown
- No dock icon (runs as a menu bar-only app)

### Install CLI Globally

```bash
sudo make install    # Copies fntoggle to /usr/local/bin (requires sudo)
```

### Install Menu Bar App

```bash
make install-app    # Copies FnToggleBar.app to /Applications
```

Then search **"FnToggleBar"** in Spotlight or open from Finder.

### Install Everything

```bash
sudo make all-install    # Build + install CLI (sudo) + install app to /Applications
```

> **Note:** `sudo` is required because the CLI is installed to `/usr/local/bin`. The menu bar app install to `/Applications` does not need sudo.

## How It Works

1. Opens a connection to `IOHIDSystem` via IOKit
2. Reads the current `HIDFKeyMode` parameter (0 = media keys, 1 = function keys)
3. Writes the opposite value via `IOHIDSetParameter` — **this applies instantly**
4. Syncs `CFPreferences` for `com.apple.keyboard` so System Settings stays in sync
5. Posts a `com.apple.keyboard.fnstatedidchange` distributed notification for other apps

## Requirements

- macOS 14+ (tested on macOS 26 Tahoe)
- Apple Silicon or Intel
- Xcode Command Line Tools (`xcode-select --install`)
- `sudo` required only for installing CLI to `/usr/local/bin` (`make install`)
- No accessibility permissions needed

## Files

```
├── fntoggle.swift          # CLI tool source
├── FnToggleBarApp.swift    # Menu bar app source
├── FnToggleBar.app.plist   # Info.plist for the .app bundle
├── Makefile                # Build system
└── .gitignore
```

## Clean / Rebuild

```bash
make clean           # Remove all build artifacts (local)
make all             # Rebuild everything
make clean-install   # Remove installed files from /usr/local/bin and /Applications
```

> **Note:** `make clean-install` uses `sudo` to remove the CLI tool from `/usr/local/bin`. It will prompt for your password.
