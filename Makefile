# FnToggle — macOS Fn Key Mode Toggle
# Instantly switches between media keys and standard function keys via IOKit

SWIFT      = swiftc
FRAMEWORKS = -framework IOKit -framework Foundation
FLAGS      = -suppress-warnings -O
INSTALL_DIR = /usr/local/bin

.PHONY: all cli app install clean

all: cli app

# ── CLI Tool ──────────────────────────────────────────────
cli: fntoggle

fntoggle: fntoggle.swift
	$(SWIFT) $(FRAMEWORKS) $(FLAGS) -o $@ $<

# ── Menu Bar App ──────────────────────────────────────────
app: FnToggleBar.app

FnToggleBar.app: FnToggleBarApp.swift
	@mkdir -p FnToggleBar.app/Contents/MacOS
	$(SWIFT) $(FRAMEWORKS) -framework Cocoa $(FLAGS) -o FnToggleBar.app/Contents/MacOS/FnToggleBar $<
	@cp FnToggleBar.app.plist FnToggleBar.app/Contents/Info.plist
	@echo "Built FnToggleBar.app"

# ── Install CLI to PATH ──────────────────────────────────
install: fntoggle
	@echo "Installing fntoggle to $(INSTALL_DIR)..."
	@mkdir -p $(INSTALL_DIR)
	cp fntoggle $(INSTALL_DIR)/fntoggle
	@echo "Done. Run 'fntoggle' from anywhere."

# ── Clean ─────────────────────────────────────────────────
clean:
	rm -f fntoggle fnprobe FnToggleBarApp
	rm -rf FnToggleBar.app
