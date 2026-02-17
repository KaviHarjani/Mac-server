import Foundation
import Network
import Combine

final class ServerManager: ObservableObject {
    static let shared = ServerManager()

    private var listener: NWListener?
    private var webSocketListener: NWListener?
    private var connections: [ConnectionHandler] = []
    private var webSocketConnections: [WebSocketConnectionHandler] = []
    
    @Published var isRunning = false
    @Published var connectedClientsCount: Int = 0
    private var relayEnabled = false
    
    /// Get list of all connected clients
    func getConnectedClients() -> [ConnectedClientInfo] {
        var clients: [ConnectedClientInfo] = []
        
        // Get local connections
        for handler in connections {
            clients.append(handler.clientInfo)
        }
        
        // Get WebSocket connections
        for handler in webSocketConnections {
            clients.append(ConnectedClientInfo(
                id: UUID(),
                endpoint: "WebSocket Client",
                isAuthenticated: handler.isAuthenticated,
                connectedAt: Date()
            ))
        }
        
        return clients
    }

    private let queue = DispatchQueue(label: "com.maciphonlock.server")

    private init() {
        loadRelaySettings()
    }
    
    private func loadRelaySettings() {
        relayEnabled = UserDefaults.standard.bool(forKey: ServerConfig.relayEnabledKey)
    }

    // MARK: - Public Methods

    func start() {
        guard !isRunning else { return }

        // Start local Bonjour server
        startLocalServer()
        
        // Start relay server if enabled
        if relayEnabled {
            startRelayServer()
        }
        
        isRunning = true
    }
    
    func setRelayEnabled(_ enabled: Bool, url: String? = nil) {
        relayEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: ServerConfig.relayEnabledKey)
        
        if let url = url {
            UserDefaults.standard.set(url, forKey: ServerConfig.relayURLKey)
        }
        
        // Restart server if running
        if isRunning {
            stop()
            start()
        }
    }
    
    func isRelayEnabled() -> Bool {
        return relayEnabled
    }
    
    func getRelayURL() -> String? {
        return UserDefaults.standard.string(forKey: ServerConfig.relayURLKey)
    }

    func stop() {
        listener?.cancel()
        listener = nil
        webSocketListener?.cancel()
        webSocketListener = nil
        isRunning = false

        // Close all connections
        for connection in connections {
            connection.close()
        }
        connections.removeAll()
        
        for connection in webSocketConnections {
            connection.close()
        }
        webSocketConnections.removeAll()

        print("Server stopped")
    }

    func broadcastActivityEvent(_ event: ActivityEvent) {
        let message = Message(type: .activityEvent, payload: try? JSONEncoder().encode(event))

        for connection in connections where connection.isAuthenticated {
            connection.send(message: message)
        }
        
        for connection in webSocketConnections where connection.isAuthenticated {
            connection.send(message: message)
        }
    }

    func broadcastStatusUpdate(_ status: ServerStatus) {
        let payload = try? JSONEncoder().encode(status)
        let message = Message(type: .statusUpdate, payload: payload)

        for connection in connections where connection.isAuthenticated {
            connection.send(message: message)
        }
        
        for connection in webSocketConnections where connection.isAuthenticated {
            connection.send(message: message)
        }
    }

    // MARK: - Private Methods
    
    private func startLocalServer() {
        do {
            let parameters = NWParameters.tcp
            parameters.includePeerToPeer = true

            // Create and start listener
            guard let port = NWEndpoint.Port(rawValue: ServerConfig.port) else {
                print("Invalid port number: \(ServerConfig.port)")
                return
            }
            listener = try NWListener(using: parameters, on: port)

            // Add Bonjour service
            let txtRecord = NWTXTRecord([
                "name": Host.current().localizedName ?? "Mac",
                "version": "1.0"
            ])
            listener?.service = NWListener.Service(
                name: "Mac-iPhone Lock",
                type: ServerConfig.serviceType,
                domain: nil,
                txtRecord: txtRecord
            )

            listener?.stateUpdateHandler = { [weak self] state in
                self?.handleListenerState(state)
            }

            listener?.newConnectionHandler = { [weak self] connection in
                self?.handleNewConnection(connection)
            }

            listener?.start(queue: queue)

            print("Local server started on port \(ServerConfig.port)")
        } catch {
            print("Failed to start local server: \(error)")
        }
    }
    
    private func startRelayServer() {
        do {
            // Create TCP parameters and add WebSocket protocol
            let parameters = NWParameters.tcp
            parameters.allowLocalEndpointReuse = true
            
            // Add WebSocket protocol to handle WebSocket upgrade
            let wsOptions = NWProtocolWebSocket.Options()
            parameters.defaultProtocolStack.applicationProtocols.insert(wsOptions, at: 0)
            
            guard let relayPort = NWEndpoint.Port(rawValue: ServerConfig.defaultRelayPort) else {
                print("Invalid relay port number: \(ServerConfig.defaultRelayPort)")
                return
            }
            webSocketListener = try NWListener(using: parameters, on: relayPort)
            
            webSocketListener?.stateUpdateHandler = { [weak self] state in
                switch state {
                case .ready:
                    print("Relay server ready on port \(ServerConfig.defaultRelayPort)")
                case .failed(let error):
                    print("Relay server failed: \(error)")
                default:
                    break
                }
            }
            
            webSocketListener?.newConnectionHandler = { [weak self] connection in
                self?.handleNewWebSocketConnection(connection)
            }
            
            webSocketListener?.start(queue: queue)
        } catch {
            print("Failed to start relay server: \(error)")
        }
    }
    
    private func handleListenerState(_ state: NWListener.State) {
        switch state {
        case .ready:
            print("Listener ready")
        case .failed(let error):
            print("Listener failed: \(error)")
            stop()
        case .cancelled:
            print("Listener cancelled")
        default:
            break
        }
    }

    private func handleNewConnection(_ connection: NWConnection) {
        let handler = ConnectionHandler(connection: connection)
        handler.delegate = self
        connections.append(handler)
        handler.start()
    }
    
    private func handleNewWebSocketConnection(_ connection: NWConnection) {
        let handler = WebSocketConnectionHandler(connection: connection)
        handler.delegate = self
        webSocketConnections.append(handler)
        handler.start()
    }
}

// MARK: - ConnectionHandlerDelegate

extension ServerManager: ConnectionHandlerDelegate {
    func connectionHandler(_ handler: ConnectionHandler, didAuthenticate success: Bool) {
        if success {
            // Send current status to the newly authenticated client
            let status = ServerStatus(
                isLocked: LockService.shared.isLocked,
                batteryLevel: LockService.shared.getBatteryLevel(),
                lastActivity: ActivityMonitor.shared.lastActivityTime
            )
            handler.sendStatusUpdate(status)
        }
    }

    func connectionHandlerDidClose(_ handler: ConnectionHandler) {
        connections.removeAll { $0 === handler }
        updateConnectedClientsCount()
    }
    
    private func updateConnectedClientsCount() {
        DispatchQueue.main.async { [weak self] in
            self?.connectedClientsCount = (self?.connections.count ?? 0) + (self?.webSocketConnections.count ?? 0)
        }
    }
}

// MARK: - WebSocketConnectionHandlerDelegate

extension ServerManager: WebSocketConnectionHandlerDelegate {
    func webSocketHandler(_ handler: WebSocketConnectionHandler, didAuthenticate success: Bool) {
        if success {
            // Send current status to the newly authenticated client
            let status = ServerStatus(
                isLocked: LockService.shared.isLocked,
                batteryLevel: LockService.shared.getBatteryLevel(),
                lastActivity: ActivityMonitor.shared.lastActivityTime
            )
            handler.sendStatusUpdate(status)
        }
        updateConnectedClientsCount()
    }

    func webSocketHandlerDidClose(_ handler: WebSocketConnectionHandler) {
        webSocketConnections.removeAll { $0 === handler }
        updateConnectedClientsCount()
    }
}
