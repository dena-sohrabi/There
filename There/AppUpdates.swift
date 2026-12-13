import Combine
import Sparkle
import SwiftUI

@MainActor
final class AppUpdates: ObservableObject {
    private let controller = SPUStandardUpdaterController(
        startingUpdater: true,
        updaterDelegate: nil,
        userDriverDelegate: nil
    )

    @Published private(set) var canCheck = false
    @Published private(set) var checksAutomatically = false
    @Published private(set) var installsAutomatically = false

    init() {
        let updater = controller.updater
        updater.publisher(for: \.canCheckForUpdates).assign(to: &$canCheck)
        updater.publisher(for: \.automaticallyChecksForUpdates).assign(to: &$checksAutomatically)
        updater.publisher(for: \.automaticallyDownloadsUpdates).assign(to: &$installsAutomatically)
    }

    func check() {
        controller.checkForUpdates(nil)
    }

    func setChecks(_ enabled: Bool) {
        controller.updater.automaticallyChecksForUpdates = enabled
    }

    func setInstalls(_ enabled: Bool) {
        controller.updater.automaticallyDownloadsUpdates = enabled
    }
}

struct UpdateMenu: View {
    @ObservedObject var updates: AppUpdates

    var body: some View {
        Section {
            Button("Check for Updates…", action: updates.check)
                .disabled(!updates.canCheck)
            Menu("Automatic Updates") {
                Toggle("Check for Updates", isOn: Binding(
                    get: { updates.checksAutomatically }, set: updates.setChecks
                ))
                Toggle("Install Updates", isOn: Binding(
                    get: { updates.installsAutomatically }, set: updates.setInstalls
                ))
                .disabled(!updates.checksAutomatically)
            }
        }
    }
}
