import SwiftUI

struct PreferencesView: View {
    @AppStorage("pin_code") private var pin: String = ""
    @AppStorage("start_on_launch") private var startOnLaunch: Bool = false
    @State private var relayEnabled: Bool = ServerManager.shared.isRelayEnabled()
    @State private var relayURL: String = ServerManager.shared.getRelayURL() ?? ""
    @State private var showPinSaved: Bool = false
    
    var body: some View {
        TabView {
            GeneralPreferencesView(
                pin: $pin,
                startOnLaunch: $startOnLaunch,
                showPinSaved: $showPinSaved
            )
            .tabItem {
                Label("General", systemImage: "gearshape")
            }
            
            NetworkPreferencesView(
                relayEnabled: $relayEnabled,
                relayURL: $relayURL
            )
            .tabItem {
                Label("Network", systemImage: "network")
            }
        }
        .frame(width: 450, height: 300)
        .alert("PIN Saved", isPresented: $showPinSaved) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Your PIN has been saved successfully.")
        }
    }
}

struct GeneralPreferencesView: View {
    @Binding var pin: String
    @Binding var startOnLaunch: Bool
    @Binding var showPinSaved: Bool
    
    var body: some View {
        Form {
            Section("Authentication") {
                HStack {
                    SecureField("PIN Code", text: $pin)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 150)
                        .help("Enter a 4-6 digit PIN")
                    
                    Button("Save PIN") {
                        if pin.count >= 4 && pin.count <= 6 {
                            showPinSaved = true
                        }
                    }
                    .disabled(pin.count < 4 || pin.count > 6)
                }
            }
            
            Section("Startup") {
                Toggle("Start server on launch", isOn: $startOnLaunch)
            }
        }
        .padding()
    }
}

struct NetworkPreferencesView: View {
    @Binding var relayEnabled: Bool
    @Binding var relayURL: String
    @State private var showRestartAlert: Bool = false
    
    var body: some View {
        Form {
            Section("Remote Access") {
                Toggle("Enable relay server for remote access", isOn: $relayEnabled)
                    .onChange(of: relayEnabled) { newValue in
                        ServerManager.shared.setRelayEnabled(newValue, url: relayURL.isEmpty ? nil : relayURL)
                        showRestartAlert = true
                    }
                
                if relayEnabled {
                    HStack {
                        Text("Relay URL:")
                        TextField("wss://relay.example.com:52522", text: $relayURL)
                            .textFieldStyle(.roundedBorder)
                    }
                }
            }
            
            Section("Local Server") {
                HStack {
                    Text("Port:")
                    Text("52521")
                        .foregroundColor(.secondary)
                }
                
                HStack {
                    Text("Service Type:")
                    Text("_maciphonelock._tcp")
                        .foregroundColor(.secondary)
                        .font(.system(.body, design: .monospaced))
                }
            }
        }
        .padding()
        .alert("Restart Required", isPresented: $showRestartAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Restart the server for changes to take effect.")
        }
    }
}

#Preview {
    PreferencesView()
}
