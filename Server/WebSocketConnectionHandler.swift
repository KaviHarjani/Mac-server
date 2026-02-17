import Foundation
import Network

protocol WebSocketConnectionHandlerDelegate: AnyObject {
    func webSocketHandler(_ handler: WebSocketConnectionHandler, didAuthenticate success: Bool)
    func webSocketHandlerDidClose(_ handler: WebSocketConnectionHandler)
}

final class WebSocketConnectionHandler {

    weak var delegate: WebSocketConnectionHandlerDelegate?

    private let connection: NWConnection
    private let queue = DispatchQueue(label: "com.maciphonlock.websocket")

    private(set) var isAuthenticated = false
    private var failedAuthAttempts = 0
    
    private var deviceName: String?
    private var deviceID: String?

    private let messageParser = MessageParser()

    init(connection: NWConnection) {
        self.connection = connection
    }

    // MARK: - Public Methods

    func start() {
        // The connection is already configured with WebSocket protocol from the NWListener
        // that was created with NWParameters.webSocket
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
        
        // Send data through WebSocket connection
        // The WebSocket framing is handled automatically by the protocol
        connection.send(content: data, completion: .contentProcessed { error in
            if let error = error {
                print("[DEBUG] WebSocket send error: \(error)")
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
            print("[DEBUG] WebSocket connection ready")
            startReceiving()
            
        case .failed(let error):
            print("[DEBUG] WebSocket connection failed: \(error)")
            close()

        case .cancelled:
            print("[DEBUG] WebSocket connection cancelled")
            delegate?.webSocketHandlerDidClose(self)

        default:
            break
        }
    }

    private func startReceiving() {
        // Receive WebSocket message
        connection.receiveMessage { [weak self] content, context, isComplete, error in
            guard let self = self else { return }

            if let error = error {
                print("[DEBUG] WebSocket receive error: \(error)")
                self.close()
                return
            }
            
            // Handle WebSocket message
            if let context = context,
               let wsMetadata = context.protocolMetadata(definition: NWProtocolWebSocket.definition) as? NWProtocolWebSocket.Metadata {
                
                // Get the opcode from metadata
                let messageType = wsMetadata.opcode
                
                switch messageType {
                case .text:
                    if let data = content, let text = String(data: data, encoding: .utf8) {
                        print("[DEBUG] WebSocket received text: \(text.prefix(50))...")
                        if let textData = text.data(using: .utf8) {
                            self.handleReceivedData(textData)
                        }
                    }
                case .binary:
                    if let data = content {
                        print("[DEBUG] WebSocket received binary: \(data.count) bytes")
                        self.handleReceivedData(data)
                    }
                case .close:
                    print("[DEBUG] WebSocket close frame received")
                    self.close()
                default:
                    break
                }
            }

            // Continue receiving
            if !isComplete {
                self.startReceiving()
            }
        }
    }

    private func handleReceivedData(_ data: Data) {
        print("[DEBUG] WebSocket handling \(data.count) bytes")
        let messages = messageParser.parse(data: data)
        print("[DEBUG] WebSocket parsed \(messages.count) messages")

        for message in messages {
            handleMessage(message)
        }
    }

    private func handleMessage(_ message: Message) {
        print("[DEBUG] WebSocket message type: \(message.type)")
        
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
            print("[DEBUG] WebSocket unknown message type: \(message.type)")
        }
    }

    private func handleAuthRequest(_ payload: Data?) {
        print("[DEBUG] WebSocket handling auth request")
        
        guard let payload = payload else {
            print("[DEBUG] WebSocket auth failed: no payload")
            sendAuthResponse(success: false, message: "Invalid auth request - no payload")
            return
        }
        
        guard let authRequest = try? JSONDecoder().decode(AuthRequest.self, from: payload) else {
            print("[DEBUG] WebSocket auth failed: decode error")
            sendAuthResponse(success: false, message: "Invalid auth request - decode failed")
            return
        }

        // Verify PIN - use same key as iOS client: "pin_code"
        let storedPIN = UserDefaults.standard.string(forKey: "pin_code") ?? "0000"
        print("[DEBUG] WebSocket stored PIN: \(storedPIN)")
        print("[DEBUG] WebSocket received pinHash: \(authRequest.pinHash)")
        
        let inputHash = authRequest.pinHash
        let storedHash = storedPIN.sha256Hash()
        print("[DEBUG] WebSocket stored hash: \(storedHash)")

        if inputHash == storedHash {
            print("[DEBUG] WebSocket auth SUCCESS")
            isAuthenticated = true
            failedAuthAttempts = 0
            sendAuthResponse(success: true, message: nil)
            delegate?.webSocketHandler(self, didAuthenticate: true)
        } else {
            print("[DEBUG] WebSocket auth FAILED - hash mismatch")
            failedAuthAttempts += 1
            sendAuthResponse(success: false, message: "Invalid PIN")

            if failedAuthAttempts >= 3 {
                close()
            }
        }
    }

    private func sendAuthResponse(success: Bool, message: String?) {
        print("[DEBUG] WebSocket sending auth response: success=\(success)")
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
