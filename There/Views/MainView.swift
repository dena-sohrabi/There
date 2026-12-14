import AppKit
import Combine
import SwiftUI

struct MainView: View {
    @EnvironmentObject private var fetcher: Fetcher
    @EnvironmentObject private var weather: WeatherStore
    @AppStorage("menuClockZone") private var menuClockZone = ""
    @AppStorage("clockSortOrder") private var sortOrder: SortOrder = .timeAscending

    @EnvironmentObject var router: Router
    @State private var currentDate = Date()
    @State private var showSlider: Bool = false
    @State var timeOffset: Double = 0
    @EnvironmentObject var appState: AppState

    var body: some View {
        let date = currentDate.addingTimeInterval(timeOffset * 3600)
        let sortedEntries = ClockReading.sorted(fetcher.entries, at: date, order: sortOrder, layout: appState.layout)
        let items = listItems(sortedEntries)
        VStack(alignment: sortedEntries.isEmpty ? .center : .leading, spacing: 2) {
            if fetcher.failed {
                Spacer()
                PrimaryButton(title: "Try Again") { fetcher.observe(fetcher.database) }
                Spacer()
            } else if sortedEntries.isEmpty {
                Spacer()
                EmptyTimezoneView()
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView(.vertical) {
                        LazyVStack(spacing: 0) {
                            // One flat ForEach: a lazy stack needs one view per
                            // element, or rows in a group stop updating.
                            ForEach(items) { item in
                                switch item {
                                case let .header(name):
                                    Text(name.isEmpty ? "Other" : name)
                                        .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.horizontal, 8).padding(.top, 6)
                                        .transition(.opacity)
                                case let .clock(reading, peers):
                                    EntryRow(reading: reading,
                                             weather: showSlider ? nil : weather.summary(for: reading.entry),
                                             highlighted: reading.id != nil && appState.highlightedEntry == reading.id)
                                        .contextMenu {
                                            actions(for: reading, in: peers, all: sortedEntries)
                                        }
                                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                                }
                            }
                        }
                        .padding(.horizontal, 6)
                        .padding(.bottom, 22)
                        // Adding, deleting, moving, grouping and re-sorting all
                        // change the order of ids; a minute tick doesn't.
                        .animation(Self.listAnimation, value: items.map(\.id))
                    }
                    .scrollIndicators(.hidden)
                    .mask {
                        VStack(spacing: 0) {
                            Rectangle()
                            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                                .frame(height: 22)
                        }
                    }
                    .task(id: appState.highlightedEntry) {
                        await flashHighlightedEntry(proxy)
                    }
                }
                .transition(.opacity)
                // Rows fade under the bottom bar, but not under the slider's labels.
                .padding(.bottom, showSlider ? 0 : -8)
            }
            if showSlider {
                EntryTimeSlider(timeOffset: $timeOffset, currentDate: currentDate)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .onDisappear {
                        withAnimation {
                            timeOffset = 0.0
                        }
                    }
            }
            BottomBarView(sortOrder: $sortOrder, showSlider: $showSlider)
        }
        .frame(maxHeight: .infinity)
        .padding(.top, 6)
        .animation(Self.listAnimation, value: sortedEntries.isEmpty)
        .task(id: appState.menuBarViewIsPresented) {
            guard appState.menuBarViewIsPresented else {
                timeOffset = 0
                showSlider = false
                return
            }
            await TimeFormatting.eachMinute { currentDate = $0 }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemClockDidChange)) { _ in
            currentDate = Date()
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            currentDate = Date()
        }
    }

    private static let listAnimation = Animation.spring(response: 0.35, dampingFraction: 0.86)

    /// Scrolls to the clock just added or edited and fades its highlight.
    private func flashHighlightedEntry(_ proxy: ScrollViewProxy) async {
        guard let id = appState.highlightedEntry else { return }
        // Let the list settle after navigating back.
        try? await Task.sleep(nanoseconds: 250_000_000)
        withAnimation(Self.listAnimation) { proxy.scrollTo("clock:\(id)") }
        try? await Task.sleep(nanoseconds: 1_100_000_000)
        guard appState.highlightedEntry == id else { return }
        withAnimation(.easeOut(duration: 0.6)) { appState.highlightedEntry = nil }
    }

    private enum ListItem: Identifiable {
        case header(String)
        case clock(ClockReading, peers: [ClockReading])

        var id: String {
            switch self {
            case let .header(name): return "group:" + name
            case let .clock(reading, _): return "clock:\(reading.id ?? -1)"
            }
        }
    }

    private func listItems(_ readings: [ClockReading]) -> [ListItem] {
        let showHeaders = !appState.layout.groups.isEmpty
        return appState.layout.sections(readings).flatMap { section in
            let header: [ListItem] = showHeaders ? [.header(section.name)] : []
            return header + section.clocks.map { ListItem.clock($0, peers: section.clocks) }
        }
    }

    @ViewBuilder
    private func actions(for reading: ClockReading, in section: [ClockReading], all: [ClockReading]) -> some View {
        let entry = reading.entry
        Button("Edit") { router.setActiveRoute(to: .editTimeZone(entryId: entry.id)) }
        if reading.isValid {
            let selected = menuClockZone == entry.timezoneIdentifier
            Button(selected ? "Remove from Menu Bar" : "Show in Menu Bar") {
                menuClockZone = selected ? "" : entry.timezoneIdentifier
            }
        }
        if let id = entry.id {
            Divider()
            Button("Move Up") {
                appState.layout.move(id, by: -1, in: all)
                sortOrder = .manual
            }.disabled(section.first?.id == id)
            Button("Move Down") {
                appState.layout.move(id, by: 1, in: all)
                sortOrder = .manual
            }.disabled(section.last?.id == id)
            Menu("Move to Group") {
                ForEach(appState.layout.names, id: \.self) { name in
                    Button(name) { appState.layout.groups[id] = name }
                        .disabled(appState.layout.groups[id] == name)
                }
                Button("New Group…") {
                    appState.prompt = Prompt(title: "New Group", placeholder: "Group name", confirmTitle: "Create") { name in
                        appState.layout.groups[id] = name
                    }
                }
                if appState.layout.groups[id] != nil {
                    Button("Remove from Group") { appState.layout.groups[id] = nil }
                }
            }
        }
        Divider()
        Button("Delete", role: .destructive) { deleteEntry(entry) }
    }

    private func deleteEntry(_ entry: Entry) {
        guard let entryId = entry.id else { return }
        Task {
            do {
                try await fetcher.database.deleteEntry(id: entryId)
            } catch {
                appState.prompt = Prompt(title: "Couldn’t delete \(entry.displayName)",
                                         message: error.localizedDescription)
            }
        }
    }
}

#Preview {
    MainView()
        .environmentObject(Fetcher(database: .preview))
        .environmentObject(WeatherStore())
        .environmentObject(Router())
        .environmentObject(AppState())
        .frame(width: 400, height: 400)
}

struct EntryTimeSlider: View {
    @Binding var timeOffset: Double
    let currentDate: Date
    @State private var previousValue: Double = 0
    @State var currentHour: Double = Date().hour

    var offset: String {
        if timeOffset == 1 || timeOffset == -1 {
            return "\(timeOffset > 0 ? "+" : "") \(timeOffset) hr"
        } else {
            return "\(timeOffset > 0 ? "+" : "")\(timeOffset) hrs"
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("\(offset)")
                    .monospaced()
                    .font(.callout)
                    .foregroundColor(.gray)
                    .contentTransition(.numericText())
                Spacer()
                Text(formattedTime())
                    .monospaced()
                    .font(.body)
                    .fontWeight(.semibold)
                    .contentTransition(.numericText())
            }
            Slider(value: $currentHour, in: 0 ... 23.5, step: 0.5)
                .onChange(of: currentHour) { newValue in
                    withAnimation {
                        timeOffset = newValue - currentDate.hour
                        if Int(newValue) != Int(previousValue) {
                            performHapticFeedback()
                        }
                        previousValue = newValue
                    }
                }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 16)
    }

    private func formattedTime() -> String {
        TimeFormatting.shortTime(currentDate.addingTimeInterval(timeOffset * 3600))
    }

    private func performHapticFeedback() {
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .default)
    }
}

extension Date {
    var hour: Double {
        Double(Calendar.current.component(.hour, from: self)) + (Calendar.current.component(.minute, from: self) >= 30 ? 0.5 : 0.0)
    }
}
