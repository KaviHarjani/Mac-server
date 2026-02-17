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
        // Method 1: Use loginwindow to lock
        let task = Process()
        task.launchPath = "/usr/bin/pmset"
        task.arguments = ["displaysleepnow"]

        do {
            try task.run()
            task.waitUntilExit()

            if task.terminationStatus == 0 {
                isLocked = true
                print("Mac locked successfully")
            } else {
                // Fallback: Use CGSession
                lockViaCGSession()
            }
        } catch {
            print("Failed to lock: \(error)")
            lockViaCGSession()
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

    // MARK: - Private Methods

    private func lockViaCGSession() {
        // Alternative method using CGSession
        let task = Process()
        task.launchPath = "/System/Library/CoreServices/Menu Extras/User.menu/Contents/Resources/CGSession"
        task.arguments = ["-suspend"]

        do {
            try task.run()
            task.waitUntilExit()
            isLocked = task.terminationStatus == 0
        } catch {
            print("CGSession lock failed: \(error)")
        }
    }
}
