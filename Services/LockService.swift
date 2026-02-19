import Foundation
import AppKit
import IOKit
import IOKit.ps
import IOKit.pwr_mgt

final class LockService {
    static let shared = LockService()

    private(set) var isLocked = false

    private var assertionID: IOPMAssertionID = 0

    private init() {}

    // MARK: - Public Methods

    func lock() {
        // Try multiple methods to lock the screen
        
        // Method 1: Use AppleScript to trigger Control+Command+Q (requires Accessibility permission)
        if lockViaAppleScript() {
            isLocked = true
            return
        }
        
        // Method 2: Use ScreenSaverEngine
        if launchScreenSaver() {
            isLocked = true
            return
        }
        
        // Method 3: Sleep display as last resort
        sleepDisplay()
    }
    
    private func lockViaAppleScript() -> Bool {
        // Use AppleScript to trigger the lock screen keyboard shortcut (Control+Command+Q)
        // Note: This requires Accessibility permissions
        let task = Process()
        task.launchPath = "/usr/bin/osascript"
        task.arguments = ["-e", """
            tell application "System Events"
                keystroke "q" using {control down, command down}
            end tell
            """]
        
        do {
            try task.run()
            task.waitUntilExit()
            
            if task.terminationStatus == 0 {
                print("Lock screen triggered via AppleScript")
                return true
            }
        } catch {
            print("AppleScript lock failed: \(error)")
        }
        return false
    }
    
    private func launchScreenSaver() -> Bool {
        // This starts the screensaver which will require password if configured
        let task = Process()
        task.launchPath = "/usr/bin/open"
        task.arguments = ["-a", "ScreenSaverEngine"]
        
        do {
            try task.run()
            task.waitUntilExit()
            
            if task.terminationStatus == 0 {
                print("Screen saver started successfully")
                return true
            }
        } catch {
            print("ScreenSaverEngine failed: \(error)")
        }
        return false
    }
    
    private func sleepDisplay() {
        // This only sleeps the display - least secure option
        let task = Process()
        task.launchPath = "/usr/bin/pmset"
        task.arguments = ["displaysleepnow"]
        
        do {
            try task.run()
            task.waitUntilExit()
            isLocked = task.terminationStatus == 0
            print("Display slept (not a true lock)")
        } catch {
            print("pmset failed: \(error)")
        }
    }

    func unlock() {
        // Cannot programmatically unlock without user interaction
        // This is a security feature
        print("Cannot programmatically unlock - requires user interaction")
    }

    func getBatteryLevel() -> Int? {
        // Get battery info using IOKit
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef],
              !sources.isEmpty else {
            return nil
        }

        for source in sources {
            guard let info = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }

            if let type = info[kIOPSTypeKey] as? String, type == kIOPSInternalBatteryType {
                if let capacity = info[kIOPSCurrentCapacityKey] as? Int {
                    return capacity
                }
            }
        }

        return nil
    }
}
