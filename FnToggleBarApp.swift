// FnToggleBar — Menu bar app for toggling Fn key behavior
// Build: swiftc -framework IOKit -framework Cocoa -suppress-warnings -o FnToggleBar FnToggleBarApp.swift
// Note: LSUIElement is set programmatically (no dock icon)

import Cocoa
import IOKit
import IOKit.hid

// ─────────────────────────────────────────────────────────
// MARK: - FnKeyManager (IOKit HID access)
// ─────────────────────────────────────────────────────────

let kHIDFKeyModeKey = "HIDFKeyMode" as CFString
let kPrefDomain = "com.apple.keyboard" as CFString
let kPrefKey = "fnState" as CFString
let kFnNotificationName = "com.apple.keyboard.fnstatedidchange"

final class FnKeyManager {
    static let shared = FnKeyManager()
    private init() {}

    private func openHIDConnection() -> io_connect_t? {
        var masterPort: mach_port_t = 0
        guard IOMainPort(mach_port_t(MACH_PORT_NULL), &masterPort) == KERN_SUCCESS else { return nil }
        guard let matching = IOServiceMatching(kIOHIDSystemClass) else { return nil }

        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(masterPort, matching, &iterator) == KERN_SUCCESS else { return nil }

        let service = IOIteratorNext(iterator)
        IOObjectRelease(iterator)
        guard service != 0 else { return nil }

        var connect: io_connect_t = 0
        let kr = IOServiceOpen(service, mach_task_self_, UInt32(kIOHIDParamConnectType), &connect)
        IOObjectRelease(service)
        return kr == KERN_SUCCESS ? connect : nil
    }

    /// 0 = media keys (Apple default), 1 = standard function keys
    func getCurrentMode() -> Int32? {
        guard let connect = openHIDConnection() else { return nil }
        defer { IOServiceClose(connect) }

        var value: Int32 = -1
        var size: IOByteCount = IOByteCount(MemoryLayout<Int32>.size)
        let kr = IOHIDGetParameter(connect, kHIDFKeyModeKey,
                                   IOByteCount(MemoryLayout<Int32>.size), &value, &size)
        return kr == KERN_SUCCESS ? value : nil
    }

    @discardableResult
    func setMode(_ mode: Int32) -> Bool {
        guard let connect = openHIDConnection() else { return false }
        defer { IOServiceClose(connect) }

        var value = mode
        let kr = IOHIDSetParameter(connect, kHIDFKeyModeKey,
                                   &value, IOByteCount(MemoryLayout<Int32>.size))
        guard kr == KERN_SUCCESS else { return false }

        CFPreferencesSetAppValue(kPrefKey,
                                 mode == 1 ? kCFBooleanTrue : kCFBooleanFalse,
                                 kPrefDomain)
        CFPreferencesAppSynchronize(kPrefDomain)

        DistributedNotificationCenter.default().postNotificationName(
            NSNotification.Name(kFnNotificationName),
            object: nil,
            userInfo: ["state": mode == 1],
            options: .deliverImmediately
        )
        return true
    }

    @discardableResult
    func toggle() -> Int32? {
        guard let current = getCurrentMode() else { return nil }
        let newMode: Int32 = current == 0 ? 1 : 0
        return setMode(newMode) ? newMode : nil
    }

    func modeDescription(_ mode: Int32) -> String {
        mode == 1 ? "Standard Function Keys (F1, F2, ...)" : "Media Keys (Brightness, Volume, ...)"
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - AppDelegate (Menu Bar UI)
// ─────────────────────────────────────────────────────────

class AppDelegate: NSObject, NSApplicationDelegate {

    private var statusItem: NSStatusItem!
    private var statusMenuItem: NSMenuItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hide from Dock
        NSApp.setActivationPolicy(.accessory)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        updateIcon()

        let menu = NSMenu()

        // Current mode (informational, not clickable)
        statusMenuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        statusMenuItem.isEnabled = false
        menu.addItem(statusMenuItem)
        updateStatusText()

        menu.addItem(NSMenuItem.separator())

        // Toggle
        let toggleItem = NSMenuItem(title: "Toggle Fn Mode", action: #selector(toggleMode), keyEquivalent: "t")
        toggleItem.target = self
        menu.addItem(toggleItem)

        menu.addItem(NSMenuItem.separator())

        // Quit
        let quitItem = NSMenuItem(title: "Quit FnToggle", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu

        // Listen for external changes
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(externalChange),
            name: NSNotification.Name(kFnNotificationName),
            object: nil
        )
    }

    @objc private func toggleMode() {
        let mgr = FnKeyManager.shared
        guard mgr.toggle() != nil else {
            let alert = NSAlert()
            alert.messageText = "Toggle Failed"
            alert.informativeText = "Could not change Fn key mode via IOKit."
            alert.alertStyle = .warning
            alert.runModal()
            return
        }
        updateIcon()
        updateStatusText()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    @objc private func externalChange(_ note: Notification) {
        DispatchQueue.main.async { [weak self] in
            self?.updateIcon()
            self?.updateStatusText()
        }
    }

    private func updateIcon() {
        guard let button = statusItem.button else { return }
        let mode = FnKeyManager.shared.getCurrentMode() ?? 0

        // Use SF Symbols (available macOS 11+)
        if mode == 1 {
            if let img = NSImage(systemSymbolName: "keyboard.badge.ellipsis", accessibilityDescription: "Fn Keys") {
                let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
                button.image = img.withSymbolConfiguration(config)
            } else {
                button.image = nil
            }
            button.title = "Fn"
            button.toolTip = "Fn Toggle — Standard Function Keys"
        } else {
            if let img = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "Media Keys") {
                let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .regular)
                button.image = img.withSymbolConfiguration(config)
            } else {
                button.image = nil
            }
            button.title = "♫"
            button.toolTip = "Fn Toggle — Media Keys"
        }
    }

    private func updateStatusText() {
        let mode = FnKeyManager.shared.getCurrentMode() ?? 0
        statusMenuItem.title = "Mode: \(FnKeyManager.shared.modeDescription(mode))"
    }
}

// ─────────────────────────────────────────────────────────
// MARK: - Entry Point (with single-instance guard)
// ─────────────────────────────────────────────────────────

// Prevent multiple instances — if already running, activate that one and exit
let runningApps = NSRunningApplication.runningApplications(withBundleIdentifier: "com.fntoggle.bar")
if let existing = runningApps.first, existing != NSRunningApplication.current {
    existing.activate()
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
