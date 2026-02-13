# FnToggle — macOS Fn Key Mode Toggle
# Instantly switches between media keys and standard function keys via IOKit

SWIFT      = swiftc
FRAMEWORKS = -framework IOKit -framework Foundation
FLAGS      = -suppress-warnings -O
INSTALL_DIR = /usr/local/bin

.PHONY: all all-install cli app install install-app clean clean-install

all: cli app

all-install: all install install-app

# ── CLI Tool ──────────────────────────────────────────────
cli: fntoggle

fntoggle: fntoggle.swift
	$(SWIFT) $(FRAMEWORKS) $(FLAGS) -o $@ $<

# ── Menu Bar App ──────────────────────────────────────────
app: FnToggleBar.app

FnToggleBar.app: FnToggleBarApp.swift AppIcon.icns
	@mkdir -p FnToggleBar.app/Contents/MacOS
	@mkdir -p FnToggleBar.app/Contents/Resources
	$(SWIFT) $(FRAMEWORKS) -framework Cocoa $(FLAGS) -o FnToggleBar.app/Contents/MacOS/FnToggleBar $<
	@cp FnToggleBar.app.plist FnToggleBar.app/Contents/Info.plist
	@cp AppIcon.icns FnToggleBar.app/Contents/Resources/AppIcon.icns
	@echo "Built FnToggleBar.app"

# ── Install CLI to PATH ──────────────────────────────────
install: fntoggle
	@echo "Installing fntoggle to $(INSTALL_DIR)..."
	@mkdir -p $(INSTALL_DIR)
	cp fntoggle $(INSTALL_DIR)/fntoggle
	@echo "Done. Run 'fntoggle' from anywhere."

# ── Install Menu Bar App to /Applications ─────────────────
install-app: FnToggleBar.app
	@echo "Installing FnToggleBar.app to /Applications..."
	@pkill -f FnToggleBar 2>/dev/null; sleep 0.5 || true
	cp -r FnToggleBar.app /Applications/
	@echo "Done. Search 'FnToggleBar' in Spotlight."

# ── Clean ─────────────────────────────────────────────────
clean:
	rm -f fntoggle fnprobe FnToggleBarApp
	rm -rf FnToggleBar.app

# ── Clean Installed Files ─────────────────────────────────
clean-install:
	@echo "Removing installed files..."
	@sudo rm -f $(INSTALL_DIR)/fntoggle 2>/dev/null && echo "Removed $(INSTALL_DIR)/fntoggle" || echo "$(INSTALL_DIR)/fntoggle not found (or permission denied)"
	@rm -rf /Applications/FnToggleBar.app 2>/dev/null && echo "Removed /Applications/FnToggleBar.app" || echo "/Applications/FnToggleBar.app not found"
	@echo "Done."
