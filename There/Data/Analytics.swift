import Foundation
import PostHog

@MainActor
enum Analytics {
    private static let enabledKey = "analyticsEnabled"
    private static var isConfigured = false

    static var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: enabledKey)
    }

    static func setEnabled(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: enabledKey)
        if enabled {
            setupIfNeeded()
        } else if isConfigured {
            PostHogSDK.shared.optOut()
            PostHogSDK.shared.close()
            isConfigured = false
        }
    }

    @discardableResult
    static func setupIfNeeded() -> Bool {
        guard isEnabled else {
            return false
        }

        if isConfigured {
            return true
        }

        guard let apiKey = configValue(for: "POSTHOG_API_KEY"), !apiKey.isEmpty else {
            return false
        }

        let host = configValue(for: "POSTHOG_HOST") ?? "https://eu.i.posthog.com"
        let config = PostHogConfig(apiKey: apiKey, host: host)
        PostHogSDK.shared.setup(config)
        PostHogSDK.shared.optIn()
        isConfigured = true
        return true
    }

    static func capture(_ event: String) {
        guard setupIfNeeded() else { return }
        PostHogSDK.shared.capture(event)
    }

    private static func configValue(for key: String) -> String? {
        if let value = Bundle.main.object(forInfoDictionaryKey: key) as? String, !value.isEmpty {
            return value
        }

        return ProcessInfo.processInfo.environment[key]
    }
}
