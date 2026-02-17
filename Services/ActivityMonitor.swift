import Foundation
import CoreGraphics
import ApplicationServices
import Combine

final class ActivityMonitor: ObservableObject {
    static let shared = ActivityMonitor()

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    @Published var lastActivityTime: Date?
    @Published var recentEvents: [ActivityEvent] = []
    private var lastMouseMoveTime: Date?

    private let debounceInterval: TimeInterval = 0.5 // Debounce mouse movement
    private let maxRecentEvents = 50

    private init() {}

    // MARK: - Public Methods

    func start() {
        // Check for accessibility permissions
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        guard AXIsProcessTrustedWithOptions(options) else {
            print("Accessibility permission not granted")
            return
        }

        setupEventTap()
    }

    func stop() {
        if let runLoopSource = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        }

        if let eventTap = eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
        }

        eventTap = nil
        runLoopSource = nil
    }

    // MARK: - Private Methods

    private func setupEventTap() {
        let eventMask: CGEventMask = (
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.mouseMoved.rawValue) |
            (1 << CGEventType.leftMouseDown.rawValue) |
            (1 << CGEventType.rightMouseDown.rawValue) |
            (1 << CGEventType.otherMouseDown.rawValue) |
            (1 << CGEventType.leftMouseDragged.rawValue) |
            (1 << CGEventType.rightMouseDragged.rawValue) |
            (1 << CGEventType.scrollWheel.rawValue)
        )

        // Create event tap
        eventTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: eventMask,
            callback: { proxy, type, event, refcon in
                return ActivityMonitor.shared.handleEvent(proxy: proxy, type: type, event: event)
            },
            userInfo: nil
        )

        guard let eventTap = eventTap else {
            print("Failed to create event tap")
            return
        }

        // Create run loop source
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)

        guard let runLoopSource = runLoopSource else {
            print("Failed to create run loop source")
            return
        }

        // Add to run loop
        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)

        // Enable the tap
        CGEvent.tapEnable(tap: eventTap, enable: true)

        print("Activity monitor started")
    }

    private func handleEvent(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        switch type {
        case .keyDown:
            handleActivity(type: .keyPress)

        case .mouseMoved, .leftMouseDragged, .rightMouseDragged:
            handleMouseMove()

        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            handleActivity(type: .mouseClick)

        case .scrollWheel:
            handleActivity(type: .scroll)

        default:
            break
        }

        return Unmanaged.passRetained(event)
    }

    private func handleActivity(type: ActivityType) {
        let now = Date()
        lastActivityTime = now

        let activityEvent = ActivityEvent(type: type, timestamp: now)
        
        // Add to recent events on main thread
        DispatchQueue.main.async { [weak self] in
            self?.recentEvents.insert(activityEvent, at: 0)
            if let self = self, self.recentEvents.count > self.maxRecentEvents {
                self.recentEvents.removeLast()
            }
        }

        // Post notification for the server to broadcast
        NotificationCenter.default.post(
            name: NSNotification.Name("ActivityDetected"),
            object: nil,
            userInfo: ["event": activityEvent]
        )
    }

    private func handleMouseMove() {
        let now = Date()

        // Debounce mouse movement
        if let lastTime = lastMouseMoveTime, now.timeIntervalSince(lastTime) < debounceInterval {
            return
        }

        lastMouseMoveTime = now
        handleActivity(type: .mouseMove)
    }
}
