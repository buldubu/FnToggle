// FnToggle CLI — Toggle macOS Fn key behavior instantly via IOKit
// Usage: fntoggle        (auto-toggle between modes)
//        fntoggle on     (force standard function keys)
//        fntoggle off    (force media keys)
//        fntoggle status (show current mode)

import Foundation
import IOKit
import IOKit.hid

// MARK: - Constants

let kIOHIDFKeyModeKey = "HIDFKeyMode" as CFString
let kPreferencesDomain = "com.apple.keyboard" as CFString
let kPreferencesKey = "fnState" as CFString
let kNotificationName = "com.apple.keyboard.fnstatedidchange"

// MARK: - IOKit HID Access

struct FnKeyManager {

    /// Open a connection to the IOHIDSystem service
    private static func openHIDConnection() -> io_connect_t? {
        var masterPort: mach_port_t = 0
        guard IOMainPort(mach_port_t(MACH_PORT_NULL), &masterPort) == KERN_SUCCESS else {
            return nil
        }

        guard let matching = IOServiceMatching(kIOHIDSystemClass) else {
            return nil
        }

        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(masterPort, matching, &iterator) == KERN_SUCCESS else {
            return nil
        }

        let service = IOIteratorNext(iterator)
        IOObjectRelease(iterator)
        guard service != 0 else {
            return nil
        }

        var connect: io_connect_t = 0
        let kr = IOServiceOpen(service, mach_task_self_, UInt32(kIOHIDParamConnectType), &connect)
        IOObjectRelease(service)
        guard kr == KERN_SUCCESS else {
            return nil
        }

        return connect
    }

    /// Get the current HIDFKeyMode: 0 = media keys, 1 = standard fn keys
    static func getCurrentMode() -> Int32? {
        guard let connect = openHIDConnection() else { return nil }
        defer { IOServiceClose(connect) }

        var value: Int32 = -1
        var size: IOByteCount = IOByteCount(MemoryLayout<Int32>.size)
        let kr = IOHIDGetParameter(connect, kIOHIDFKeyModeKey,
                                   IOByteCount(MemoryLayout<Int32>.size), &value, &size)
        return kr == KERN_SUCCESS ? value : nil
    }

    /// Set the HIDFKeyMode. Returns true on success.
    @discardableResult
    static func setMode(_ mode: Int32) -> Bool {
        guard let connect = openHIDConnection() else { return false }
        defer { IOServiceClose(connect) }

        var value = mode
        let kr = IOHIDSetParameter(connect, kIOHIDFKeyModeKey,
                                   &value, IOByteCount(MemoryLayout<Int32>.size))
        guard kr == KERN_SUCCESS else { return false }

        // Sync to CFPreferences so System Settings reflects the change
        CFPreferencesSetAppValue(kPreferencesKey,
                                 mode == 1 ? kCFBooleanTrue : kCFBooleanFalse,
                                 kPreferencesDomain)
        CFPreferencesAppSynchronize(kPreferencesDomain)

        // Post distributed notification so other apps know
        DistributedNotificationCenter.default().postNotificationName(
            NSNotification.Name(kNotificationName),
            object: nil,
            userInfo: ["state": mode == 1],
            options: .deliverImmediately
        )

        return true
    }

    /// Toggle between modes, returns the NEW mode, or nil on failure
    static func toggle() -> Int32? {
        guard let current = getCurrentMode() else { return nil }
        let newMode: Int32 = current == 0 ? 1 : 0
        return setMode(newMode) ? newMode : nil
    }
}

// MARK: - CLI

func printMode(_ mode: Int32) {
    if mode == 1 {
        print("✅ Standard function keys (F1 = F1, F2 = F2, ...)")
        print("   Hold Fn for media controls")
    } else {
        print("✅ Media keys (F1 = brightness↓, F2 = brightness↑, ...)")
        print("   Hold Fn for standard function keys")
    }
}

func main() {
    let args = CommandLine.arguments

    if args.count > 1 {
        switch args[1].lowercased() {
        case "on":
            guard FnKeyManager.setMode(1) else {
                print("❌ Failed to set standard function keys mode")
                exit(1)
            }
            print("Switched to:")
            printMode(1)

        case "off":
            guard FnKeyManager.setMode(0) else {
                print("❌ Failed to set media keys mode")
                exit(1)
            }
            print("Switched to:")
            printMode(0)

        case "status":
            guard let mode = FnKeyManager.getCurrentMode() else {
                print("❌ Failed to read current mode")
                exit(1)
            }
            print("Current mode:")
            printMode(mode)

        default:
            print("Usage: fntoggle [on|off|status]")
            print("  (no args)  Toggle between modes")
            print("  on         Standard function keys (F1=F1)")
            print("  off        Media keys (F1=brightness)")
            print("  status     Show current mode")
            exit(1)
        }
    } else {
        // Auto-toggle
        guard let current = FnKeyManager.getCurrentMode() else {
            print("❌ Failed to read current Fn key mode.")
            print("   Try running with sudo, or check IOKit access.")
            exit(1)
        }

        print("Was:")
        printMode(current)
        print("")

        guard let newMode = FnKeyManager.toggle() else {
            print("❌ Failed to toggle Fn key mode")
            exit(1)
        }

        print("Now:")
        printMode(newMode)
    }
}

main()
