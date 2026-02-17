import AppKit

final class MainWindowController: NSWindowController {

    private var statusViewController: StatusViewController?

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 500, height: 400),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )

        window.title = "Mac-iPhone Lock Server"
        window.center()
        window.makeKeyAndOrderFront(nil)

        super.init(window: window)

        setupUI()
        setupToolbar()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Setup

    private func setupUI() {
        statusViewController = StatusViewController()
        window?.contentViewController = statusViewController
    }

    private func setupToolbar() {
        let toolbar = NSToolbar(identifier: "MainToolbar")
        toolbar.delegate = self
        toolbar.displayMode = .iconAndLabel
        window?.toolbar = toolbar
    }
}

// MARK: - NSToolbarDelegate

extension MainWindowController: NSToolbarDelegate {
    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        switch itemIdentifier.rawValue {
        case "StartServer":
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.label = "Start"
            item.image = NSImage(systemSymbolName: "play.fill", accessibilityDescription: "Start")
            item.target = self
            item.action = #selector(startServer)
            return item

        case "StopServer":
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.label = "Stop"
            item.image = NSImage(systemSymbolName: "stop.fill", accessibilityDescription: "Stop")
            item.target = self
            item.action = #selector(stopServer)
            return item

        case "Preferences":
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.label = "Settings"
            item.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: "Settings")
            item.target = self
            item.action = #selector(showPreferences)
            return item

        default:
            return nil
        }
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        return [
            NSToolbarItem.Identifier("StartServer"),
            NSToolbarItem.Identifier("StopServer"),
            .flexibleSpace,
            NSToolbarItem.Identifier("Preferences")
        ]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        return toolbarDefaultItemIdentifiers(toolbar)
    }

    // MARK: - Actions

    @objc private func startServer() {
        ServerManager.shared.start()
        ActivityMonitor.shared.start()
        statusViewController?.updateStatus("Server running")
    }

    @objc private func stopServer() {
        ServerManager.shared.stop()
        ActivityMonitor.shared.stop()
        statusViewController?.updateStatus("Server stopped")
    }

    @objc private func showPreferences() {
        let preferencesController = PreferencesWindowController()
        preferencesController.showWindow(nil)
    }
}
