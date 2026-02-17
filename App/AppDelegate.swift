import AppKit
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {

    private var serverManager: ServerManager?
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        print("[DEBUG] AppDelegate: applicationDidFinishLaunching START")
        
        // Set app to accessory mode (menu bar only, no Dock icon)
        NSApp.setActivationPolicy(.accessory)
        
        // Initialize the server
        serverManager = ServerManager.shared
        
        // Create menu bar status item
        setupStatusBar()
        
        // Start server immediately on launch
        startServer()

        // Register for activity notifications
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleActivityDetected(_:)),
            name: NSNotification.Name("ActivityDetected"),
            object: nil
        )
    }
    
    private func setupStatusBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "lock.shield", accessibilityDescription: "Mac-iPhone Lock")
            button.toolTip = "Mac-iPhone Lock Server"
        }
        
        let menu = NSMenu()
        
        // Server status
        let statusMenuItem = NSMenuItem(title: "Server: Running", action: nil, keyEquivalent: "")
        statusMenuItem.isEnabled = false
        menu.addItem(statusMenuItem)
        
        // Connected clients (clickable to show list)
        let clientsItem = NSMenuItem(title: "Clients: 0", action: #selector(showConnectedClients), keyEquivalent: "")
        clientsItem.target = self
        menu.addItem(clientsItem)
        
        menu.addItem(NSMenuItem.separator())
        
        // Show window
        menu.addItem(NSMenuItem(title: "Show Window", action: #selector(showMainWindow), keyEquivalent: "w"))
        
        // Preferences
        menu.addItem(NSMenuItem(title: "Preferences...", action: #selector(showPreferences), keyEquivalent: ","))
        
        menu.addItem(NSMenuItem.separator())
        
        // Quit
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(quitApp), keyEquivalent: "q"))
        
        statusItem?.menu = menu
        
        // Update client count periodically
        Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.updateClientCount()
        }
    }
    
    private func updateClientCount() {
        guard let menu = statusItem?.menu else { return }
        let count = ServerManager.shared.connectedClientsCount
        if let item = menu.items.first(where: { $0.title.hasPrefix("Clients:") }) {
            item.title = "Clients: \(count)"
        }
    }
    
    @objc private func showMainWindow() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        
        // Show the main window
        if let window = NSApp.windows.first {
            window.makeKeyAndOrderFront(nil)
        }
    }
    
    @objc private func showPreferences() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        
        if #available(macOS 13.0, *) {
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        } else {
            NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
        }
    }
    
    @objc private func showConnectedClients() {
        let clients = ServerManager.shared.getConnectedClients()
        
        let message: String
        if clients.isEmpty {
            message = "No clients connected."
        } else {
            let clientList = clients.enumerated().map { index, client in
                let authStatus = client.isAuthenticated ? "Authenticated" : "Not authenticated"
                let timeFormatter = DateFormatter()
                timeFormatter.timeStyle = .medium
                let timeString = timeFormatter.string(from: client.connectedAt)
                return "\(index + 1). \(client.endpoint)\n   Status: \(authStatus)\n   Connected: \(timeString)"
            }.joined(separator: "\n\n")
            message = "Connected Clients (\(clients.count)):\n\n\(clientList)"
        }
        
        let alert = NSAlert()
        alert.messageText = "Connected Clients"
        alert.informativeText = message
        alert.alertStyle = .informational
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
    
    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
    
    func startServer() {
        serverManager?.start()
        ActivityMonitor.shared.start()
        print("[DEBUG] Server started on port 52521")
    }

    func applicationWillTerminate(_ notification: Notification) {
        serverManager?.stop()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Don't quit when window closes - keep running in menu bar
        return false
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        return true
    }

    // MARK: - Activity Handling

    @objc private func handleActivityDetected(_ notification: Notification) {
        guard let event = notification.userInfo?["event"] as? ActivityEvent else { return }

        // Send activity to connected clients
        serverManager?.broadcastActivityEvent(event)
    }
}
