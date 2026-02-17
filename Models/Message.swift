import Foundation

enum MessageType: UInt8 {
    case ping = 0x01
    case pong = 0x02
    case lock = 0x10
    case unlock = 0x11
    case snapshot = 0x20
    case snapshotData = 0x21
    case activityEvent = 0x30
    case authRequest = 0x40
    case authResponse = 0x41
    case statusUpdate = 0x50
}

struct Message {
    static let magicBytes: [UInt8] = [0x4D, 0x49]

    let type: MessageType
    let payload: Data?

    init(type: MessageType, payload: Data? = nil) {
        self.type = type
        self.payload = payload
    }

    func encode() -> Data {
        var data = Data(Message.magicBytes)
        data.append(type.rawValue)

        let payloadData = payload ?? Data()
        var length = UInt32(payloadData.count).bigEndian
        data.append(Data(bytes: &length, count: 4))
        data.append(payloadData)

        return data
    }
}

struct ServerStatus: Codable {
    let isLocked: Bool
    let batteryLevel: Int?
    let lastActivity: Date?
}

struct AuthRequest: Codable {
    let pinHash: String
}

struct AuthResponse: Codable {
    let success: Bool
    let message: String?
}

struct SnapshotPayload: Codable {
    let imageData: String
}
