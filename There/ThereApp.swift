//
//  ThereApp.swift
//  There
//
//  Created by Dena Sohrabi on 9/2/24.
//

import AppKit
import Combine
import MenuBarExtraAccess
import SwiftUI

@main
struct ThereApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @Environment(\.openWindow) var openWindow
    @StateObject private var appState = AppState.shared
    @AppStorage("menuClockZone") private var menuClockZone = ""
    @State private var menuDate = Date()
    @StateObject var router: Router = Router()
    var body: some Scene {
        MenuBarExtra {
            DatabaseView()
                .frame(width: 320)
                .frame(minHeight: 300)
                .frame(maxHeight: 600)
                .background {
                    if #unavailable(macOS 26.0) {
                        Color(NSColor.windowBackgroundColor).opacity(0.78).ignoresSafeArea()
                    }
                }
                .environmentObject(appState)
                .environmentObject(appState.weather)
                .environmentObject(router)
        } label: {
            HStack(spacing: 4) {
                Image(nsImage: Self.menuIcon).accessibilityLabel("There")
                if let title = TimeFormatting.menuClock(menuDate, identifier: menuClockZone) {
                    Text(verbatim: title).monospacedDigit()
                }
            }
            .task(id: menuClockZone) {
                guard TimeZone(identifier: menuClockZone) != nil else { return }
                await TimeFormatting.eachMinute { menuDate = $0 }
            }
            .onAppear {
                if !UserDefaults.standard.bool(forKey: "hasCompletedInitialSetup"),
                   NSClassFromString("XCTestCase") == nil {
                    openWindow(id: "init")
                }
            }
            .foregroundColor(.primary)
        }
        .menuBarExtraAccess(isPresented: $appState.menuBarViewIsPresented)
        .menuBarExtraStyle(.window)
        .windowResizability(.contentSize)

        WindowGroup("init", id: "init") {
            InitialView()
                .fixedSize()
                .frame(width: 600, height: 400)
                .environmentObject(appState)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 600, height: 400)
        .defaultPosition(.center)
        .windowResizability(.contentSize)
        #if MAC_OS_VERSION_15_0
            .windowBackgroundDragBehavior(.enabled)
        #endif

        Settings {
            Text("Coming soon...")
        }
        #if MAC_OS_VERSION_15_0
            .windowStyle(.plain)
        #endif
            .defaultSize(width: 600, height: 400)
            .windowResizability(.automatic)
    }

    private static let menuIcon: NSImage = {
        let image = NSImage(named: "appIcon")?.copy() as? NSImage ?? NSImage()
        if image.size.height > 0 {
            image.size = NSSize(width: 20 * image.size.width / image.size.height, height: 20)
        }
        image.isTemplate = true
        return image
    }()
}

extension EnvironmentValues {
    @Entry var database: AppDatabase = .preview
}

private struct DatabaseView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Group {
            if let fetcher = appState.fetcher {
                ContentView().environment(\.database, fetcher.database)
                    .environmentObject(fetcher)
            } else if appState.failed {
                VStack(spacing: 12) {
                    Text("Couldn’t open your clocks").font(.headline)
                    Text("Check available disk space and file permissions, then try again.")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    PrimaryButton(title: "Try Again") { appState.load() }
                    SecondaryButton(title: "Quit") { NSApp.terminate(nil) }
                }
                .padding(24)
            } else {
                ProgressView()
            }
        }
    }
}

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()
    let weather = WeatherStore()
    @Published var updates: AppUpdates?
    @Published private(set) var fetcher: Fetcher?
    @Published private(set) var failed = false
    @Published var layout: ClockLayout = UserDefaults.standard.data(forKey: "clockLayout")
        .flatMap { try? JSONDecoder().decode(ClockLayout.self, from: $0) } ?? ClockLayout() {
        didSet {
            UserDefaults.standard.set(try? JSONEncoder().encode(layout), forKey: "clockLayout")
            if sharing { updateExport() }
        }
    }
    @Published private(set) var sharing = UserDefaults.standard.bool(forKey: "shareWithRaycast")
    @Published var exportFailed = false
    private var observation: AnyCancellable?
    @Published var menuBarViewIsPresented: Bool = false

    func load() {
        failed = false
        Task { [weak self] in
            do {
                let database = try await Task.detached { try AppDatabase.open() }.value
                guard let self else { return }
                let fetcher = Fetcher(database: database)
                self.fetcher = fetcher
                observation = fetcher.$entries.removeDuplicates().sink { [weak self] entries in
                    guard let self, self.fetcher?.failed == false else { return }
                    var layout = self.layout
                    layout.retain(Set(entries.compactMap(\.id)))
                    if layout != self.layout { self.layout = layout }
                    self.weather.update(entries)
                    if self.sharing { self.updateExport(entries) }
                }
            } catch {
                self?.failed = true
            }
        }
    }

    func setSharing(_ enabled: Bool) {
        do {
            if enabled {
                guard let fetcher, !fetcher.failed else { return }
                try RaycastExport.write(fetcher.entries, layout: layout)
            } else {
                try RaycastExport.remove()
            }
            sharing = enabled
            UserDefaults.standard.set(enabled, forKey: "shareWithRaycast")
        } catch {
            exportFailed = true
        }
    }

    private func updateExport(_ entries: [Entry]? = nil) {
        guard let fetcher, !fetcher.failed else { return }
        do {
            try RaycastExport.write(entries ?? fetcher.entries, layout: layout)
        } catch {
            exportFailed = true
        }
    }

    func presentMenu() {
        menuBarViewIsPresented = true
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if flag, let window = sender.windows.first(where: { $0.isVisible && $0.canBecomeMain }) {
            window.makeKeyAndOrderFront(nil)
        } else {
            AppState.shared.presentMenu()
        }
        return false
    }

    func applicationDidFinishLaunching(_: Notification) {
        guard NSClassFromString("XCTestCase") == nil else { return }
        #if !DEBUG
        AppState.shared.updates = AppUpdates()
        #endif
        Analytics.setupIfNeeded()
        AppState.shared.load()
        NotificationCenter.default.addObserver(forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main) { _ in
            Task { @MainActor in AppState.shared.weather.schedule() }
        }
    }
}
