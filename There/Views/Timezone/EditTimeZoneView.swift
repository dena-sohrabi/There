import SwiftUI

struct EditTimeZoneView: View {
    var entryId: Int64?
    @Environment(\.database) var database
    @StateObject private var searchCompleter = SearchCompleter()
    @EnvironmentObject var router: Router

    @State var entry: Entry?
    @State var isSaving = false
    @State var saveError: String?
    @State var image: NSImage?
    @State var name = ""
    @State var city = ""
    @State var selectedTimeZone: TimeZone?
    @State var isShowingPopover = false
    @State var countryEmoji = ""
    @State var pickedFlag = false

    @State var isLoading = true
    @State var errorMessage: String?
    /// The photo as it was loaded, to tell whether the user changed it
    @State var loadedImage: NSImage?

    var body: some View {
        VStack(alignment: .center, spacing: 0) {
            if isLoading {
                ProgressView()
            } else if entry != nil {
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
                    isEditing: true,
                    saveEntry: saveEntry
                )
            } else {
                NotFoundView()
            }

            if let errorMessage = errorMessage {
                Text(errorMessage)
                    .foregroundColor(.red)
            }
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
        .task {
            if entry == nil {
                await loadEntry()
            }
        }
    }

    private func loadEntry() async {
        await MainActor.run {
            isLoading = true
        }
        do {
            let fetchedEntry: Entry?
            if let id = entryId {
                fetchedEntry = try await database.entry(id: id)
            } else {
                fetchedEntry = nil
            }
            let photo = fetchedEntry?.photoData.flatMap { database.imageStore.image(for: $0) }

            await MainActor.run {
                entry = fetchedEntry

                if let entry = fetchedEntry {
                    name = entry.name
                    city = entry.city
                    selectedTimeZone = TimeZone(identifier: entry.timezoneIdentifier)
                    countryEmoji = entry.flag ?? ""
                }

                image = photo
                loadedImage = photo
                isLoading = false
            }
        } catch {
            await MainActor.run {
                errorMessage = "Failed to load entry: \(error.localizedDescription)"
                isLoading = false
            }
        }
    }
}

#Preview {
    EditTimeZoneView(entryId: 1712)
        .frame(width: 300, height: 400)
        .environment(\.database, .preview)
}
