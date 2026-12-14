import ServiceManagement
import SwiftUI

struct SettingsButton: View {
    @Environment(\.openWindow) var openWindow
    @Environment(\.openURL) var openURL
    @EnvironmentObject var appState: AppState
    @EnvironmentObject private var fetcher: Fetcher
    @EnvironmentObject private var weather: WeatherStore
    @Environment(\.database) var database: AppDatabase
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var showWeather = false
    @State private var showClockPicker = false
    @AppStorage("menuClockZone") private var menuClockZone = ""
    @AppStorage("analyticsEnabled") private var analyticsEnabled = false
    @Binding var sortOrder: SortOrder

    var body: some View {
        Menu {
            Toggle("Launch at Login", isOn: Binding(
                get: { launchAtLogin },
                set: { enabled in
                    do { try setLaunchAtLogin(enabled) }
                    catch {
                        appState.prompt = Prompt(title: "Couldn’t update Launch at Login",
                                                 message: error.localizedDescription)
                    }
                    launchAtLogin = SMAppService.mainApp.status == .enabled
                    if SMAppService.mainApp.status == .requiresApproval {
                        SMAppService.openSystemSettingsLoginItems()
                    }
                }
            ))
            Picker("Sort Order", selection: $sortOrder) {
                Text("Earliest First").tag(SortOrder.timeAscending)
                Text("Latest First").tag(SortOrder.timeDescending)
                Text("Manual").tag(SortOrder.manual)
            }
            Menu("Menu Bar Clock") {
                Button("Choose Time Zone…") { showClockPicker = true }
                Divider()
                Picker("Menu Bar Clock", selection: $menuClockZone) {
                    Text("Icon Only").tag("")
                    Text("UTC").tag("Etc/UTC")
                    ForEach(MenuClockZones.shortcuts(entries: fetcher.entries, selected: menuClockZone), id: \.self) { identifier in
                        Text(MenuClockZones.label(for: identifier)).tag(identifier)
                    }
                }
                .pickerStyle(.inline)
            }
            Button("Weather…") { showWeather = true }
            if weather.provider != .off {
                Button(weather.loading ? "Syncing Weather…" : "Sync Weather Now") { weather.refresh() }
                    .disabled(weather.loading)
                if let website = weather.provider.website {
                    Link("Weather by \(weather.provider.rawValue)", destination: website)
                }
            }
            Toggle("Share Clocks with Raycast", isOn: Binding(
                get: { appState.sharing },
                set: { enabled in
                    if enabled { confirmSharing() } else { appState.setSharing(false) }
                }
            ))
            Toggle("Share Anonymous Analytics", isOn: Binding(
                get: { analyticsEnabled },
                set: { enabled in
                    analyticsEnabled = enabled
                    Analytics.setEnabled(enabled)
                }
            ))

            if let updates = appState.updates {
                UpdateMenu(updates: updates)
            }

            Section("Support") {
                Button("DM on X") {
                    openURL(URL(string: "https://twitter.com/messages/compose?recipient_id=1434101346110689282")!)
                }
                Button("Email Us") {
                    openMailComposer(to: "support@there.pm",
                                          subject: "Support Request",
                                          body: "Hello, I need assistance with...")
                }
            }
            Section {
                Button("Open Website") {
                    openURL(URL(string: "https://there.pm")!)
                }
                Button("Follow on X") {
                    openURL(URL(string: "https://x.com/ThereHQ")!)
                }
            }

            #if targetEnvironment(simulator) || DEBUG
                Section("Dev & Debug") {
                    Button("Clear Cache & Data") {
                        UserDefaults.standard.removeObject(forKey: "hasCompletedInitialSetup")
                        Task {
                            do {
                                try await database.deleteAllEntries()
                            } catch {
                                print("Can't clear DB \(error)")
                            }
                        }
                    }
                }
            #endif

            Divider()

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: .command)
        } label: {
            Image(systemName: "gearshape.fill")
                .font(.body)
        }
        .buttonStyle(SettingsButtonStyle())
        .onReceive(appState.$menuBarViewIsPresented) { visible in
            if visible { launchAtLogin = SMAppService.mainApp.status == .enabled }
        }
        .popover(isPresented: $showClockPicker, arrowEdge: .top) {
            MenuClockZoneSearch(isPresented: $showClockPicker, selection: $menuClockZone)
        }
        .popover(isPresented: $showWeather, arrowEdge: .top) {
            WeatherSettings(store: weather)
        }
    }

    private func confirmSharing() {
        appState.prompt = Prompt(
            title: "Share clocks with Raycast?",
            message: "There will keep a local file of names, cities, groups and time zones for the Raycast extension. Turning sharing off removes the file.",
            confirmTitle: "Share"
        ) { _ in appState.setSharing(true) }
    }

    func openMailComposer(to recipient: String, subject: String? = nil, body: String? = nil) {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = recipient

        var queryItems = [URLQueryItem]()
        if let subject = subject {
            queryItems.append(URLQueryItem(name: "subject", value: subject))
        }
        if let body = body {
            queryItems.append(URLQueryItem(name: "body", value: body))
        }

        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }

        guard let emailURL = components.url else {
            print("Invalid email URL")
            return
        }

        openURL(emailURL)
    }
}

#Preview {
    SettingsButton(sortOrder: .constant(.timeAscending))
        .environmentObject(AppState())
        .environmentObject(Fetcher(database: .preview))
        .environmentObject(WeatherStore())
}

struct SettingsButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) var scheme
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(isHovered ? .primary : .secondary)
            .frame(height: 28)
            .padding(.horizontal, 8)
            .background(isHovered ? backgroundColor : .clear)
            .cornerRadius(8)
            .onHover { hovering in
                withAnimation {
                    isHovered = hovering
                }
            }
    }

    private var backgroundColor: Color {
        scheme == .dark ? Color(.gray).opacity(0.2) : .white
    }
}
