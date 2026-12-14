import SwiftUI

struct AddTimezone: View {
    @Environment(\.database) var database
    @StateObject private var searchCompleter = SearchCompleter()

    @EnvironmentObject var router: Router

    @State var isSaving = false
    @EnvironmentObject var appState: AppState
    @State var image: NSImage?
    @State var name = ""
    @State var city = ""
    @State var selectedTimeZone: TimeZone? = nil
    @State var isShowingPopover = false
    @State var countryEmoji = ""

    var body: some View {
        VStack(alignment: .center, spacing: 0) {
            IconSection(
                image: $image,
                countryEmoji: $countryEmoji
            )

            FormSection(
                name: $name,
                city: $city,
                selectedTimeZone: $selectedTimeZone,
                isShowingPopover: $isShowingPopover,
                searchCompleter: searchCompleter,
                countryEmoji: $countryEmoji,
                image: $image,
                saveEntry: saveEntry
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)

        .overlay(alignment: .topLeading) {
            Titlebar()
                .padding(6)
        }
        .disabled(isSaving)
    }
}

#Preview {
    AddTimezone()
        .frame(width: 300, height: 400)
        .environment(\.database, .preview)
        .environmentObject(Router())
        .environmentObject(AppState())
}
