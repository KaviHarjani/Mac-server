import Foundation

struct ServerConfig {
    static let serviceName = "Mac-iPhone Lock"
    static let serviceType = "_maciphonlock._tcp"
    static let port: UInt16 = 52521
    
    // Relay server configuration
    static let relayEnabledKey = "relay_enabled"
    static let relayURLKey = "relay_url"
    static let defaultRelayPort: UInt16 = 52522
}

enum ServerConnectionMode: Int {
    case localOnly = 0
    case relayEnabled = 1
}
