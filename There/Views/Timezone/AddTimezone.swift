import SwiftUI

struct AddTimezone: View {
    @Environment(\.database) var database
    @StateObject private var searchCompleter = SearchCompleter()

    @EnvironmentObject var router: Router

    @State var isSaving = false
    @State var saveError: String?
    @State var image: NSImage?
    @State var name = ""
    @State var city = ""
    @State var selectedTimeZone: TimeZone? = nil
    @State var isShowingPopover = false
    @State var countryEmoji = ""
    @State var pickedFlag = false

    var body: some View {
        VStack(alignment: .center, spacing: 0) {
            IconSection(
                image: $image,
                countryEmoji: $countryEmoji,
                pickedFlag: $pickedFlag
            )

            FormSection(
                name: $name,
                city: $city,
                selectedTimeZone: $selectedTimeZone,
                isShowingPopover: $isShowingPopover,
                searchCompleter: searchCompleter,
                countryEmoji: $countryEmoji,
                image: $image,
                pickedFlag: pickedFlag,
                saveEntry: saveEntry
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)

        .overlay(alignment: .topLeading) {
            Titlebar()
                .padding(6)
        }
        .disabled(isSaving)
        .alert("Failed to save entry", isPresented: Binding(
            get: { saveError != nil }, set: { if !$0 { saveError = nil } }
        )) {} message: { Text(saveError ?? "") }
    }
}

#Preview {
    AddTimezone()
        .frame(width: 300, height: 400)
}
