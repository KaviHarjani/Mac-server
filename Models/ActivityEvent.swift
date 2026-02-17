import Foundation

enum ActivityType: String, Codable {
    case keyPress = "keyPress"
    case mouseMove = "mouseMove"
    case mouseClick = "mouseClick"
    case scroll = "scroll"
}

struct ActivityEvent: Codable, Identifiable {
    let id: UUID
    let type: ActivityType
    let timestamp: Date
    
    init(type: ActivityType, timestamp: Date) {
        self.id = UUID()
        self.type = type
        self.timestamp = timestamp
    }
}
