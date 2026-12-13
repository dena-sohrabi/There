import AppKit
import Combine
import SwiftUI

struct MainView: View {
    @EnvironmentObject private var fetcher: Fetcher
    @EnvironmentObject private var weather: WeatherStore
    @AppStorage("menuClockZone") private var menuClockZone = ""
    @AppStorage("clockSortOrder") private var sortOrder: SortOrder = .timeAscending
    @State private var deleteFailed = false
    @State private var groupTarget: Int64?
    @State private var groupName = ""

    @EnvironmentObject var router: Router
    @State private var currentDate = Date()
    @State private var showSlider: Bool = false
    @State var timeOffset: Double = 0
    @EnvironmentObject var appState: AppState

    var body: some View {
        let date = currentDate.addingTimeInterval(timeOffset * 3600)
        let sortedEntries = ClockReading.sorted(fetcher.entries, at: date, order: sortOrder, layout: appState.layout)
        VStack(alignment: sortedEntries.isEmpty ? .center : .leading, spacing: 2) {
            if fetcher.failed {
                Spacer()
                PrimaryButton(title: "Try Again") { fetcher.observe(fetcher.database) }
                Spacer()
            } else if sortedEntries.isEmpty {
                Spacer()
                EmptyTimezoneView()
                Spacer()
            } else {
                ScrollView(.vertical) {
                    LazyVStack(spacing: 0) {
                        ForEach(appState.layout.sections(sortedEntries), id: \.name) { section in
                            if !appState.layout.groups.isEmpty {
                                Text(section.name.isEmpty ? "Other" : section.name)
                                    .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 8).padding(.top, 6)
                            }
                            ForEach(section.clocks) { reading in
                                EntryRow(reading: reading, weather: showSlider ? nil : weather.summary(for: reading.entry))
                                    .contextMenu {
                                        actions(for: reading, in: section.clocks, all: sortedEntries)
                                    }
                            }
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.bottom, 22)
                }
                .scrollIndicators(.hidden)
                .mask {
                    VStack(spacing: 0) {
                        Rectangle()
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                            .frame(height: 22)
                    }
                }
                .padding(.bottom, -8)
            }
            if showSlider {
                EntryTimeSlider(timeOffset: $timeOffset, currentDate: currentDate)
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
        .alert("Couldn’t delete entry", isPresented: $deleteFailed) {}
        .alert("New Group", isPresented: Binding(get: { groupTarget != nil }, set: { if !$0 { groupTarget = nil } }), presenting: groupTarget) { id in
            TextField("Group name", text: $groupName)
            Button("Cancel", role: .cancel) {}
            Button("Create") {
                appState.layout.groups[id] = groupName.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            .disabled(groupName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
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
                    groupName = ""
                    groupTarget = id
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
                deleteFailed = true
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
