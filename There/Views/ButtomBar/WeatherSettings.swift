import SwiftUI

struct WeatherSettings: View {
    @ObservedObject var store: WeatherStore
    @Environment(\.dismiss) private var dismiss
    @State private var selection: WeatherProvider
    @State private var key = ""
    @State private var keyError = false

    init(store: WeatherStore) {
        self.store = store
        _selection = State(initialValue: store.provider)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Weather", selection: $selection) {
                ForEach(WeatherProvider.allCases, id: \.self) { provider in
                    Text(provider.rawValue).tag(provider)
                }
            }
            .onChange(of: selection) { _ in
                key = ""
                keyError = false
            }
            if let website = selection.website {
                Text("There looks up saved cities with Apple and sends rounded city coordinates to \(selection.rawValue), never contact names. Syncs at 8 AM local time while There is running.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if selection.needsKey {
                    SecureField("API key (blank to reuse saved key)", text: $key)
                    if keyError {
                        Text("Enter an API key and allow Keychain access.").font(.caption).foregroundStyle(.red)
                    }
                }
                Link("Weather by \(selection.rawValue)", destination: website)
                if selection == store.provider {
                    Text(store.loading ? "Syncing…" : store.status).font(.caption)
                }
            }
            HStack {
                Button("Cancel") { dismiss() }
                Spacer()
                Button(selection == .off ? "Save" : "Save & Sync") {
                    do {
                        try store.configure(selection, key: key)
                        dismiss()
                    } catch {
                        keyError = true
                    }
                }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(width: 290)
    }
}
