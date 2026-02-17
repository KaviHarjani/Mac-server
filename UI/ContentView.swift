import SwiftUI

struct ContentView: View {
    @ObservedObject private var serverManager = ServerManager.shared
    @ObservedObject private var activityMonitor = ActivityMonitor.shared
    @State private var serverStatus = "Server stopped"
    @State private var connectedClients: Int = 0
    @State private var localIPAddress: String = "Unknown"
    
    var body: some View {
        VStack(spacing: 20) {
            // Server Status Header
            HStack {
                Circle()
                    .fill(serverManager.isRunning ? Color.green : Color.red)
                    .frame(width: 12, height: 12)
                
                Text(serverManager.isRunning ? "Server Running" : "Server Stopped")
                    .font(.headline)
                
                Spacer()
            }
            .padding(.horizontal)
            .padding(.top)
            
            // Server Info
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("IP Address:")
                        .fontWeight(.medium)
                    Text(localIPAddress)
                    Spacer()
                    Button(action: {
                        localIPAddress = getLocalIPAddress()
                    }) {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.borderless)
                    .help("Refresh IP address")
                    Button(action: {
                        copyToClipboard(localIPAddress)
                    }) {
                        Image(systemName: "doc.on.doc")
                    }
                    .buttonStyle(.borderless)
                    .help("Copy IP address")
                }
                
                HStack {
                    Text("Port:")
                        .fontWeight(.medium)
                    Text("52521")
                    Spacer()
                }
                
                HStack {
                    Text("Connected Clients:")
                        .fontWeight(.medium)
                    Text("\(connectedClients)")
                    Spacer()
                }
                
                HStack {
                    Text("Last Activity:")
                        .fontWeight(.medium)
                    if let lastActivity = activityMonitor.lastActivityTime {
                        Text(lastActivity, style: .time)
                    } else {
                        Text("No activity yet")
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                }
            }
            .padding(.horizontal)
            
            Divider()
            
            // Activity Log
            VStack(alignment: .leading) {
                Text("Recent Activity")
                    .font(.headline)
                    .padding(.horizontal)
                
                List(activityMonitor.recentEvents) { event in
                    HStack {
                        Image(systemName: eventIcon(for: event.type))
                            .foregroundColor(eventColor(for: event.type))
                            .frame(width: 24)
                        
                        VStack(alignment: .leading) {
                            Text(event.type.rawValue)
                                .font(.subheadline)
                            Text(event.timestamp, style: .time)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                    }
                    .padding(.vertical, 4)
                }
                .listStyle(.bordered)
            }
            
            Divider()
            
            // Control Buttons
            HStack(spacing: 16) {
                Button(action: {
                    serverManager.start()
                    activityMonitor.start()
                    serverStatus = "Server running"
                    localIPAddress = getLocalIPAddress()
                }) {
                    Label("Start", systemImage: "play.fill")
                }
                .buttonStyle(.borderedProminent)
                .disabled(serverManager.isRunning)
                
                Button(action: {
                    serverManager.stop()
                    activityMonitor.stop()
                    serverStatus = "Server stopped"
                }) {
                    Label("Stop", systemImage: "stop.fill")
                }
                .buttonStyle(.bordered)
                .disabled(!serverManager.isRunning)
            }
            .padding(.bottom)
        }
        .frame(minWidth: 400, minHeight: 400)
        .onReceive(serverManager.$connectedClientsCount) { count in
            connectedClients = count
        }
        .onAppear {
            localIPAddress = getLocalIPAddress()
        }
    }
    
    private func getLocalIPAddress() -> String {
        var address: String = "Unknown"
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        
        guard getifaddrs(&ifaddr) == 0 else { return address }
        guard let firstAddr = ifaddr else { return address }
        
        defer {
            freeifaddrs(ifaddr)
        }
        
        for ptr in sequence(first: firstAddr, next: { $0.pointee.ifa_next }) {
            let interface = ptr.pointee
            
            // Safely check ifa_addr
            guard let ifaAddr = interface.ifa_addr else {
                continue
            }
            
            // Check for IPv4 interface
            let addrFamily = ifaAddr.pointee.sa_family
            if addrFamily == UInt8(AF_INET) {
                // Check for en0 (WiFi) or en1 (Ethernet)
                let name = String(cString: interface.ifa_name)
                if name == "en0" || name == "en1" {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    let result = getnameinfo(ifaAddr, socklen_t(ifaAddr.pointee.sa_len),
                                &hostname, socklen_t(hostname.count),
                                nil, socklen_t(0), NI_NUMERICHOST)
                    if result == 0 {
                        address = String(cString: hostname)
                    }
                    break
                }
            }
        }
        
        return address
    }
    
    private func copyToClipboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
    
    private func eventIcon(for type: ActivityType) -> String {
        switch type {
        case .keyPress:
            return "keyboard"
        case .mouseMove:
            return "cursorarrow.motionlines"
        case .mouseClick:
            return "cursorarrow.click"
        case .scroll:
            return "scroll"
        }
    }
    
    private func eventColor(for type: ActivityType) -> Color {
        switch type {
        case .keyPress:
            return .purple
        case .mouseMove:
            return .blue
        case .mouseClick:
            return .orange
        case .scroll:
            return .green
        }
    }
}

#Preview {
    ContentView()
}
