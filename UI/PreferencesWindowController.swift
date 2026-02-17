import AppKit

final class PreferencesWindowController: NSWindowController {

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 320),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )

        window.title = "Preferences"
        window.center()

        super.init(window: window)

        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        let contentView = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 320))

        // PIN Section
        let pinLabel = NSTextField(labelWithString: "PIN Code:")
        pinLabel.translatesAutoresizingMaskIntoConstraints = false

        let pinField = NSSecureTextField()
        pinField.translatesAutoresizingMaskIntoConstraints = false
        pinField.placeholderString = "4-6 digits"
        
        let currentPIN = UserDefaults.standard.string(forKey: "server_pin") ?? ""
        pinField.stringValue = currentPIN

        let savePinButton = NSButton(title: "Save PIN", target: self, action: #selector(savePIN(_:)))
        savePinButton.translatesAutoresizingMaskIntoConstraints = false
        savePinButton.tag = 100
        savePinButton.identifier = NSUserInterfaceItemIdentifier("pinField")

        // Status section
        let statusLabel = NSTextField(labelWithString: "Server:")
        statusLabel.translatesAutoresizingMaskIntoConstraints = false

        let startOnLaunch = NSButton(checkboxWithTitle: "Start server on launch", target: self, action: #selector(toggleStartOnLaunch(_:)))
        startOnLaunch.translatesAutoresizingMaskIntoConstraints = false
        startOnLaunch.state = UserDefaults.standard.bool(forKey: "start_on_launch") ? .on : .off

        // Relay section
        let relayLabel = NSTextField(labelWithString: "Remote Access:")
        relayLabel.translatesAutoresizingMaskIntoConstraints = false

        let enableRelay = NSButton(checkboxWithTitle: "Enable relay server for remote access", target: self, action: #selector(toggleRelay(_:)))
        enableRelay.translatesAutoresizingMaskIntoConstraints = false
        enableRelay.state = ServerManager.shared.isRelayEnabled() ? .on : .off

        let relayURLLabel = NSTextField(labelWithString: "Relay URL:")
        relayURLLabel.translatesAutoresizingMaskIntoConstraints = false

        let relayURLField = NSTextField()
        relayURLField.translatesAutoresizingMaskIntoConstraints = false
        relayURLField.placeholderString = "wss://relay.example.com:52522"
        relayURLField.stringValue = ServerManager.shared.getRelayURL() ?? ""

        contentView.addSubview(pinLabel)
        contentView.addSubview(pinField)
        contentView.addSubview(savePinButton)
        contentView.addSubview(statusLabel)
        contentView.addSubview(startOnLaunch)
        contentView.addSubview(relayLabel)
        contentView.addSubview(enableRelay)
        contentView.addSubview(relayURLLabel)
        contentView.addSubview(relayURLField)

        NSLayoutConstraint.activate([
            pinLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 30),
            pinLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 30),
            pinLabel.widthAnchor.constraint(equalToConstant: 80),

            pinField.centerYAnchor.constraint(equalTo: pinLabel.centerYAnchor),
            pinField.leadingAnchor.constraint(equalTo: pinLabel.trailingAnchor, constant: 10),
            pinField.widthAnchor.constraint(equalToConstant: 150),

            savePinButton.centerYAnchor.constraint(equalTo: pinLabel.centerYAnchor),
            savePinButton.leadingAnchor.constraint(equalTo: pinField.trailingAnchor, constant: 10),

            statusLabel.topAnchor.constraint(equalTo: pinLabel.bottomAnchor, constant: 30),
            statusLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 30),

            startOnLaunch.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 15),
            startOnLaunch.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 30),

            relayLabel.topAnchor.constraint(equalTo: startOnLaunch.bottomAnchor, constant: 30),
            relayLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 30),

            enableRelay.topAnchor.constraint(equalTo: relayLabel.bottomAnchor, constant: 10),
            enableRelay.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 30),

            relayURLLabel.topAnchor.constraint(equalTo: enableRelay.bottomAnchor, constant: 15),
            relayURLLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 30),
            relayURLLabel.widthAnchor.constraint(equalToConstant: 80),

            relayURLField.centerYAnchor.constraint(equalTo: relayURLLabel.centerYAnchor),
            relayURLField.leadingAnchor.constraint(equalTo: relayURLLabel.trailingAnchor, constant: 10),
            relayURLField.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -30)
        ])

        window?.contentView = contentView
    }

    @objc private func savePIN(_ sender: NSButton) {
        // Find the text field - we need to get it from the window's content view
        guard let contentView = window?.contentView else { return }
        
        // Find all text fields and get the one for PIN
        var pinField: NSTextField?
        for subview in contentView.subviews {
            if let field = subview as? NSSecureTextField {
                pinField = field
                break
            }
        }
        
        guard let pin = pinField?.stringValue, pin.count >= 4, pin.count <= 6 else {
            showAlert(message: "PIN must be 4-6 digits")
            return
        }

        UserDefaults.standard.set(pin, forKey: "server_pin")
        showAlert(message: "PIN saved successfully")
    }

    @objc private func toggleStartOnLaunch(_ sender: NSButton) {
        UserDefaults.standard.set(sender.state == .on, forKey: "start_on_launch")
    }
    
    @objc private func toggleRelay(_ sender: NSButton) {
        // Find the relay URL field
        guard let contentView = window?.contentView else { return }
        
        var relayURLField: NSTextField?
        for subview in contentView.subviews {
            if let field = subview as? NSTextField, field.placeholderString == "wss://relay.example.com:52522" {
                relayURLField = field
                break
            }
        }
        
        let url = relayURLField?.stringValue
        ServerManager.shared.setRelayEnabled(sender.state == .on, url: url)
        
        if sender.state == .on {
            showAlert(message: "Relay server enabled. Restart the server for changes to take effect.")
        } else {
            showAlert(message: "Relay server disabled. Restart the server for changes to take effect.")
        }
    }

    private func showAlert(message: String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.alertStyle = .informational
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}
