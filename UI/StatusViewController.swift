import AppKit

final class StatusViewController: NSViewController {

    private var statusLabel: NSTextField!
    private var activityTableView: NSTableView!
    private var activityLog: [ActivityEvent] = []

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 500, height: 400))
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    private func setupUI() {
        // Status Section
        let statusContainer = NSView()
        statusContainer.translatesAutoresizingMaskIntoConstraints = false
        statusContainer.wantsLayer = true
        statusContainer.layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
        statusContainer.layer?.cornerRadius = 8

        let statusIcon = NSImageView()
        statusIcon.translatesAutoresizingMaskIntoConstraints = false
        statusIcon.image = NSImage(systemSymbolName: "server.rack", accessibilityDescription: "Server")
        statusIcon.contentTintColor = .systemBlue

        statusLabel = NSTextField(labelWithString: "Server stopped")
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.font = .systemFont(ofSize: 16, weight: .semibold)

        statusContainer.addSubview(statusIcon)
        statusContainer.addSubview(statusLabel)

        // Activity Log Section
        let activityLabel = NSTextField(labelWithString: "Activity Log")
        activityLabel.translatesAutoresizingMaskIntoConstraints = false
        activityLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        activityLabel.textColor = .secondaryLabelColor

        let scrollView = NSScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.hasVerticalScroller = true

        activityTableView = NSTableView()
        activityTableView.delegate = self
        activityTableView.dataSource = self
        activityTableView.headerView = nil
        activityTableView.rowHeight = 30

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("ActivityColumn"))
        column.width = 450
        activityTableView.addTableColumn(column)

        scrollView.documentView = activityTableView

        view.addSubview(statusContainer)
        view.addSubview(activityLabel)
        view.addSubview(scrollView)

        NSLayoutConstraint.activate([
            statusContainer.topAnchor.constraint(equalTo: view.topAnchor, constant: 20),
            statusContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            statusContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            statusContainer.heightAnchor.constraint(equalToConstant: 60),

            statusIcon.leadingAnchor.constraint(equalTo: statusContainer.leadingAnchor, constant: 16),
            statusIcon.centerYAnchor.constraint(equalTo: statusContainer.centerYAnchor),
            statusIcon.widthAnchor.constraint(equalToConstant: 30),
            statusIcon.heightAnchor.constraint(equalToConstant: 30),

            statusLabel.leadingAnchor.constraint(equalTo: statusIcon.trailingAnchor, constant: 12),
            statusLabel.centerYAnchor.constraint(equalTo: statusContainer.centerYAnchor),

            activityLabel.topAnchor.constraint(equalTo: statusContainer.bottomAnchor, constant: 24),
            activityLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),

            scrollView.topAnchor.constraint(equalTo: activityLabel.bottomAnchor, constant: 8),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -20)
        ])

        // Listen for activity notifications
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleActivity(_:)),
            name: NSNotification.Name("ActivityDetected"),
            object: nil
        )
    }

    func updateStatus(_ status: String) {
        statusLabel.stringValue = status
    }

    @objc private func handleActivity(_ notification: Notification) {
        guard let event = notification.userInfo?["event"] as? ActivityEvent else { return }

        activityLog.insert(event, at: 0)

        if activityLog.count > 50 {
            activityLog.removeLast()
        }

        activityTableView.reloadData()
    }
}

// MARK: - NSTableViewDataSource

extension StatusViewController: NSTableViewDataSource {
    func numberOfRows(in tableView: NSTableView) -> Int {
        return activityLog.count
    }
}

// MARK: - NSTableViewDelegate

extension StatusViewController: NSTableViewDelegate {
    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let event = activityLog[row]

        let cell = NSTextField(labelWithString: "\(event.type.rawValue) - \(event.timestamp)")
        cell.font = .systemFont(ofSize: 13)

        return cell
    }
}
