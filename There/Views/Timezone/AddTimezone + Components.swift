import AppKit
import CoreLocation
import SwiftUI

// MARK: - IconView

struct IconView: View {
    @Binding var image: NSImage?
    @Binding var countryEmoji: String
    @Binding var pickedFlag: Bool

    @State private var showPopover = false
    @State private var showingFlags = false
    @State private var showingXAccountInput = false
    @State private var showingTGAccountInput = false
    @State private var username = ""

    var body: some View {
        iconContent
            .frame(width: 70, height: 70)
            .onTapGesture { showPopover = true }
            .popover(isPresented: $showPopover) { popoverContent }
    }

    private var iconContent: some View {
        Group {
            if let image = image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                    .clipShape(Circle())
            } else if !countryEmoji.isEmpty {
                flagView
            } else {
                placeholderView
            }
        }
    }

    private var flagView: some View {
        Circle()
            .fill(.white)
            .overlay(Text(countryEmoji).font(.largeTitle))
    }

    private var placeholderView: some View {
        Circle()
            .fill(.gray.opacity(0.1))
            .overlay(
                Image(systemName: "photo.badge.plus")
                    .font(.title)
                    .foregroundColor(.gray.opacity(0.8))
            )
    }

    private var popoverContent: some View {
        VStack {
            importButtons

            if showingFlags {
                FlagPicker { flag in
                    countryEmoji = flag
                    pickedFlag = true
                    // A photo would hide the flag
                    image = nil
                    showPopover = false
                }
            } else if showingXAccountInput {
                SocialMediaInput(platform: "X", username: $username, image: $image, isPresented: $showPopover)
            } else if showingTGAccountInput {
                SocialMediaInput(platform: "Telegram", username: $username, image: $image, isPresented: $showPopover)
            }
        }
        .padding()
    }

    private var importButtons: some View {
        HStack(alignment: .center, spacing: 0) {
            Text("Set from").foregroundColor(.secondary)
            Button("Telegram") {
                username = ""
                showingFlags = false
                showingXAccountInput = false
                showingTGAccountInput = true
            }
            .buttonStyle(.link)
            .padding(.horizontal, 2)
            Text("/").foregroundColor(.secondary).padding(.horizontal, 2)
            Button("X") {
                username = ""
                showingFlags = false
                showingTGAccountInput = false
                showingXAccountInput = true
            }
            .buttonStyle(.link)
            .padding(.horizontal, 2)
            Text("/").foregroundColor(.secondary).padding(.horizontal, 2)
            Button("Finder") {
                showingFlags = false
                showingXAccountInput = false
                showingTGAccountInput = false
                if let selectedImage = Utils.shared.selectPhoto() {
                    image = selectedImage
                    showPopover = false
                }

            }.buttonStyle(.link).padding(.horizontal, 2)
            Text("/").foregroundColor(.secondary).padding(.horizontal, 2)
            Button("Flag") {
                showingXAccountInput = false
                showingTGAccountInput = false
                showingFlags = true
            }
            .buttonStyle(.link)
            .padding(.horizontal, 2)
        }
    }
}

struct FlagPicker: View {
    let onPick: (String) -> Void
    @State private var query = ""

    var body: some View {
        let flags = CountryFlag.matching(query)
        VStack(spacing: 8) {
            Input(text: $query, placeholder: "Search for a country")
                .onSubmit {
                    if !query.isEmpty, let first = flags.first { onPick(first.emoji) }
                }
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(36), spacing: 4), count: 6), spacing: 4) {
                    ForEach(flags) { flag in
                        Button { onPick(flag.emoji) } label: {
                            Text(flag.emoji).font(.title).frame(width: 36, height: 32)
                        }
                        .buttonStyle(.plain)
                        .help(flag.name)
                        .accessibilityLabel(flag.name)
                    }
                }
            }
            .frame(width: 250, height: 200)
        }
        .padding(.top, 8)
    }
}

struct CitySearchResultRow: View, Equatable {
    let result: TimeZoneSearchResult

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(result.title)

                Text(result.subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    static func == (lhs: CitySearchResultRow, rhs: CitySearchResultRow) -> Bool {
        lhs.result == rhs.result
    }
}

// MARK: - CitySearchResults

struct CitySearchResults: View {
    @ObservedObject var searchCompleter: SearchCompleter
    @Binding var isShowingPopover: Bool
    @Binding var selectedCity: String
    @Binding var selectedTimezone: TimeZone?
    @Binding var countryEmoji: String
    /// Whether the user picked the flag, so choosing a location must keep it
    var pickedFlag = false
    var onZoneSelected: ((TimeZone) -> Void)? = nil
    @FocusState private var isFocused: Bool
    @State private var selectedIndex: Int = -1
    @State private var selectionTask: Task<Void, Never>?
    @State private var lookupFailed = false

    var body: some View {
        VStack(spacing: 0) {
            CustomTextField(text: $searchCompleter.queryFragment, placeholder: "Search for a city or timezone", onKeyDown: handleKeyEvent)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, 6)
                .frame(width: 280, height: 32)
                .background(AdaptiveColors.textFieldBackground)
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(isFocused ? .blue : AdaptiveColors.textFieldBorder.opacity(0.5), lineWidth: 1)
                )
                .focused($isFocused)
                .foregroundColor(AdaptiveColors.textColor)
                .padding(.vertical)

            ScrollViewReader { proxy in
                List(Array(searchCompleter.results.enumerated()), id: \.element.id) { item in
                    let index = item.offset
                    let result = item.element

                    Button(action: {
                        self.selectCity(result)
                    }) {
                        CitySearchResultRow(result: result)
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(selectedIndex == index ? Color.accentColor.opacity(0.1) : Color.clear)
                    .id(index)
                }
                .listStyle(PlainListStyle())
                .onChange(of: searchCompleter.queryFragment) { _ in
                    selectionTask?.cancel()
                    selectedIndex = -1
                }
                .onChange(of: selectedIndex) { newValue in
                    if newValue >= 0 {
                        // This handles all scrolling scenarios, including scrolling to the bottom
                        // when the last item is selected:
                        // 1. It triggers whenever selectedIndex changes.
                        // 2. It scrolls to the newly selected item if it's in the list (index >= 0).
                        // 3. The .center anchor attempts to center the item in the visible area.
                        // 4. For the last item, this effectively scrolls to the bottom of the list.
                        // 5. It also ensures that the selected item is always visible, even if it's
                        //    not the last item.
                        proxy.scrollTo(newValue, anchor: .center)
                    }
                }
            }
        }
        .frame(width: 300, height: 400)
        .onDisappear { selectionTask?.cancel() }
        .alert("Please select a location and timezone", isPresented: $lookupFailed) {}
    }

    private func handleKeyEvent(_ direction: KeyboardNavigationDirection) -> Bool {
        switch direction {
        case .up, .down:
            moveSelection(direction: direction)
        case .enter:
            if selectedIndex >= 0 && selectedIndex < searchCompleter.results.count {
                selectCity(searchCompleter.results[selectedIndex])
            } else if let first = searchCompleter.results.first, !searchCompleter.queryFragment.isEmpty {
                selectCity(first)
            }
        }
        return true
    }

    private func moveSelection(direction: KeyboardNavigationDirection) {
        let itemCount = searchCompleter.results.count
        switch direction {
        case .up:
            if selectedIndex > 0 {
                // If not at the top of the list, move up one item
                selectedIndex -= 1
            } else if selectedIndex == 0 {
                // If at the top of the list, move focus to the search field
                selectedIndex = -1
            } else if selectedIndex == -1 {
                // If focus is on the search field, move to the bottom of the list
                selectedIndex = itemCount - 1
            }
        case .down:
            if selectedIndex == -1 {
                // If focus is on the search field and there are items, select the first item
                if itemCount > 0 {
                    selectedIndex = 0
                }
            } else if selectedIndex < itemCount - 1 {
                // If not at the bottom of the list, move down one item
                selectedIndex += 1
            } else if selectedIndex == itemCount - 1 {
                // If at the bottom of the list, move focus back to the search field
                selectedIndex = -1
            }
        case .enter:
            // Enter key handling is done in handleKeyEvent
            break
        }
    }

    private func selectCity(_ result: TimeZoneSearchResult) {
        selectionTask?.cancel()
        selectionTask = Task {
            var zone = await result.getTimeZone()
            if zone == nil, !Task.isCancelled, result.coordinate == nil {
                let matches = try? await CLGeocoder().geocodeAddressString(result.locationName)
                zone = matches?.first?.timeZone
            }
            guard !Task.isCancelled else { return }
            guard let zone else {
                lookupFailed = true
                return
            }

            if let onZoneSelected {
                onZoneSelected(zone)
                isShowingPopover = false
                return
            }
            selectedCity = result.locationName
            selectedTimezone = zone
            if pickedFlag {
                isShowingPopover = false
                return
            }
            countryEmoji = Utils.shared.getCountryEmoji(for: result.countryCode ?? "")
            if result.type == .city, countryEmoji.isEmpty, !zone.identifier.hasPrefix("Etc/") {
                lookUpFlag(for: result.title, cityName: result.locationName)
            }
            isShowingPopover = false
        }
    }

    private func lookUpFlag(for address: String, cityName: String) {
        let geocoder = CLGeocoder()
        geocoder.geocodeAddressString(address) { [self] placemarks, _ in
            if let placemark = placemarks?.first {
                DispatchQueue.main.async {
                    guard selectedCity == cityName, selectedTimezone == placemark.timeZone,
                          countryEmoji.isEmpty else { return }
                    countryEmoji = Utils.shared.getCountryEmoji(for: placemark.isoCountryCode ?? "")
                }
            }
        }
    }

}

struct CustomTextField: NSViewRepresentable {
    @Binding var text: String
    var placeholder: String
    var onKeyDown: (KeyboardNavigationDirection) -> Bool

    func makeNSView(context: Context) -> NSTextField {
        let textField = NSTextField()
        textField.placeholderString = placeholder
        textField.delegate = context.coordinator
        textField.focusRingType = .none
        textField.drawsBackground = true
        textField.backgroundColor = .white
        textField.isBordered = false
        textField.textColor = .black
        return textField
    }

    func updateNSView(_ nsView: NSTextField, context: Context) {
        context.coordinator.parent = self
        // Assigning an unchanged value would still reset the cursor
        if nsView.stringValue != text {
            nsView.stringValue = text
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: CustomTextField

        init(_ parent: CustomTextField) {
            self.parent = parent
        }

        func controlTextDidChange(_ obj: Notification) {
            if let textField = obj.object as? NSTextField {
                parent.text = textField.stringValue
            }
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.moveUp(_:)) {
                return parent.onKeyDown(.up)
            } else if commandSelector == #selector(NSResponder.moveDown(_:)) {
                return parent.onKeyDown(.down)
            } else if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                return parent.onKeyDown(.enter)
            }
            return false
        }
    }
}

enum KeyboardNavigationDirection {
    case up, down, enter
}
