import Foundation
import Network

protocol ConnectionHandlerDelegate: AnyObject {
    func connectionHandler(_ handler: ConnectionHandler, didAuthenticate success: Bool)
    func connectionHandlerDidClose(_ handler: ConnectionHandler)
}

struct ConnectedClientInfo {
    let id: UUID
    let endpoint: String
    let isAuthenticated: Bool
    let connectedAt: Date
}

final class ConnectionHandler: Identifiable {
    
    let id = UUID()

    weak var delegate: ConnectionHandlerDelegate?

    private let connection: NWConnection
    private let queue = DispatchQueue(label: "com.maciphonlock.connection")

    private(set) var isAuthenticated = false
    private var failedAuthAttempts = 0
    private let connectedAt = Date()

    private let messageParser = MessageParser()
    
    /// Get information about this connected client
    var clientInfo: ConnectedClientInfo {
        let endpointString = connection.endpoint.debugDescription
        return ConnectedClientInfo(
            id: id,
            endpoint: endpointString,
            isAuthenticated: isAuthenticated,
            connectedAt: connectedAt
        )
    }

    init(connection: NWConnection) {
        self.connection = connection
    }

    // MARK: - Public Methods

    func start() {
        connection.stateUpdateHandler = { [weak self] state in
            self?.handleState(state)
        }
        connection.start(queue: queue)
    }

    func close() {
        connection.cancel()
    }

    func send(message: Message) {
        let data = message.encode()
        connection.send(content: data, completion: .contentProcessed { error in
            if let error = error {
                print("[DEBUG] Send error: \(error)")
            }
        })
    }

    func sendStatusUpdate(_ status: ServerStatus) {
        let payload = try? JSONEncoder().encode(status)
        let message = Message(type: .statusUpdate, payload: payload)
        send(message: message)
    }

    // MARK: - Private Methods

    private func handleState(_ state: NWConnection.State) {
        switch state {
        case .ready:
            print("[DEBUG] Connection ready from: \(connection.endpoint)")
            startReceiving()

        case .failed(let error):
            print("[DEBUG] Connection failed: \(error)")
            close()

        case .cancelled:
            print("[DEBUG] Connection cancelled")
            delegate?.connectionHandlerDidClose(self)

        default:
            break
        }
    }

    private func startReceiving() {
        receiveNextMessage()
    }

    private func receiveNextMessage() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            guard let self = self else { return }

            if let error = error {
                print("[DEBUG] Receive error: \(error)")
                self.close()
                return
            }

            if let data = data, !data.isEmpty {
                self.handleReceivedData(data)
            }

            if !isComplete {
                self.receiveNextMessage()
            }
        }
    }

    private func handleReceivedData(_ data: Data) {
        print("[DEBUG] Server received \(data.count) bytes")
        
        let messages = messageParser.parse(data: data)
        print("[DEBUG] Parsed \(messages.count) messages")

        for message in messages {
            do {
                try self.handleMessage(message)
            } catch {
                print("[DEBUG] Error handling message: \(error)")
            }
        }
    }

    private func handleMessage(_ message: Message) throws {
        print("[DEBUG] Received message type: \(message.type)")
        
        switch message.type {
        case .ping:
            send(message: Message(type: .pong))

        case .authRequest:
            handleAuthRequest(message.payload)

        case .lock:
            if isAuthenticated {
                LockService.shared.lock()
            }

        case .unlock:
            if isAuthenticated {
                LockService.shared.unlock()
            }

        case .snapshot:
            if isAuthenticated {
                handleSnapshotRequest()
            }

        default:
            print("[DEBUG] Unknown message type: \(message.type)")
        }
    }

    private func handleAuthRequest(_ payload: Data?) {
        print("[DEBUG] Handling auth request")
        
        guard let payload = payload else {
            print("[DEBUG] No payload in auth request")
            sendAuthResponse(success: false, message: "Invalid auth request - no payload")
            return
        }
        
        guard let authRequest = try? JSONDecoder().decode(AuthRequest.self, from: payload) else {
            print("[DEBUG] Failed to decode auth request")
            sendAuthResponse(success: false, message: "Invalid auth request - decode failed")
            return
        }

        // Use the same key as the iOS client: "pin_code"
        let storedPIN = UserDefaults.standard.string(forKey: "pin_code") ?? "0000"
        print("[DEBUG] Stored PIN: \(storedPIN)")
        print("[DEBUG] Received pinHash: \(authRequest.pinHash)")
        
        let inputHash = authRequest.pinHash
        let storedHash = storedPIN.sha256Hash()
        print("[DEBUG] Stored hash: \(storedHash)")

        if inputHash == storedHash {
            print("[DEBUG] Authentication successful")
            isAuthenticated = true
            failedAuthAttempts = 0
            sendAuthResponse(success: true, message: nil)
            delegate?.connectionHandler(self, didAuthenticate: true)
        } else {
            print("[DEBUG] Authentication failed - hash mismatch")
            failedAuthAttempts += 1
            sendAuthResponse(success: false, message: "Invalid PIN")

            if failedAuthAttempts >= 3 {
                close()
            }
        }
    }

    private func sendAuthResponse(success: Bool, message: String?) {
        print("[DEBUG] Sending auth response: success=\(success), message=\(message ?? "nil")")
        let response = AuthResponse(success: success, message: message)
        let payload = try? JSONEncoder().encode(response)
        let msg = Message(type: .authResponse, payload: payload)
        send(message: msg)
    }

    private func handleSnapshotRequest() {
        CameraService.shared.captureSnapshot { [weak self] imageData in
            guard let self = self else { return }

            if let imageData = imageData {
                let base64 = imageData.base64EncodedString()
                let payload = SnapshotPayload(imageData: base64)
                let payloadData = try? JSONEncoder().encode(payload)
                let message = Message(type: .snapshotData, payload: payloadData)
                self.send(message: message)
            }
        }
    }
}
