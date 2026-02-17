import Foundation

final class MessageParser {

    private var buffer = Data()
    private static let magicBytes: [UInt8] = [0x4D, 0x49]
    private let lock = NSLock()

    func parse(data: Data) -> [Message] {
        lock.lock()
        defer { lock.unlock() }
        
        buffer.append(data)
        print("[DEBUG] Server MessageParser: buffer now has \(buffer.count) bytes")

        var messages: [Message] = []

        while buffer.count >= 7 {
            // Convert to array for safer access
            let bufferArray = [UInt8](buffer)
            
            guard bufferArray.count >= 2 else {
                break
            }
            
            // Check magic bytes
            guard bufferArray[0] == Self.magicBytes[0], bufferArray[1] == Self.magicBytes[1] else {
                // Skip invalid byte
                buffer.removeFirst(1)
                continue
            }

            guard bufferArray.count >= 3 else {
                break
            }
            
            // Get message type
            guard let type = MessageType(rawValue: bufferArray[2]) else {
                buffer.removeFirst(1)
                continue
            }

            guard bufferArray.count >= 7 else {
                break
            }
            
            // Get payload length safely (4 bytes, big endian)
            let b0 = UInt32(bufferArray[3])
            let b1 = UInt32(bufferArray[4])
            let b2 = UInt32(bufferArray[5])
            let b3 = UInt32(bufferArray[6])
            let length = (b0 << 24) | (b1 << 16) | (b2 << 8) | b3

            // Check if we have the full message
            let totalLength = 7 + Int(length)
            guard bufferArray.count >= totalLength else {
                break // Wait for more data
            }

            // Extract payload from array to avoid subdata issues
            let payload: Data?
            if length > 0 {
                var payloadBytes = [UInt8]()
                for i in 7..<totalLength {
                    payloadBytes.append(bufferArray[i])
                }
                payload = Data(payloadBytes)
            } else {
                payload = nil
            }

            // Create message
            let message = Message(type: type, payload: payload)
            messages.append(message)
            print("[DEBUG] Server MessageParser: parsed message \(type)")

            // Remove processed data
            buffer.removeFirst(totalLength)
        }

        return messages
    }

    func reset() {
        lock.lock()
        defer { lock.unlock() }
        buffer.removeAll()
    }
}
