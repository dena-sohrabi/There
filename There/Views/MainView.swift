import AppKit
import Combine
import SwiftUI

struct MainView: View {
    @StateObject private var fetcher = Fetcher()
    @State private var sortOrder: SortOrder = .timeAscending
    @Environment(\.database) var database: AppDatabase
    @EnvironmentObject var router: Router
    @State private var currentDate = Date()
    @State private var isAtBottom: Bool = false
    @State private var showSlider: Bool = false
    @State var timeOffset: Double = 0
    @EnvironmentObject var appState: AppState

    var body: some View {
        let sortedEntries = self.sortedEntries
        VStack(alignment: sortedEntries.isEmpty ? .center : .leading, spacing: 2) {
            if sortedEntries.isEmpty {
                Spacer()
                EmptyTimezoneView()
                Spacer()
            } else {
                ScrollView(.vertical) {
                    LazyVStack(spacing: 0) {
                        ForEach(sortedEntries) { entry in
                            EntryRow(entry: entry, currentDate: currentDate, timeOffset: $timeOffset)
                                .contextMenu {
                                    Button("Edit") {
                                        router.setActiveRoute(to: .editTimeZone(entryId: entry.id))
                                    }
                                    Button("Delete", role: .destructive) {
                                        deleteEntry(entry)
                                    }
                                }

                                .id(entry.id)
                        }
                        .animation(.easeInOut(duration: 0.1), value: sortedEntries.count)
                        Color.clear
                            .frame(height: 2)
                            .onAppear {
                                isAtBottom = true
                            }
                            .onDisappear {
                                isAtBottom = false
                            }
                    }
                    .padding(.horizontal, 6)
                }
                .scrollIndicators(.hidden)
            }
            if showSlider {
                EntryTimeSlider(timeOffset: $timeOffset)
                    .onDisappear {
                        withAnimation {
                            timeOffset = 0.0
                        }
                    }
            }
            BottomBarView(isAtBottom: $isAtBottom, sortOrder: $sortOrder, showSlider: $showSlider)
        }
        .frame(maxHeight: .infinity)
        .padding(.top, 6)
        .task {
            // Times show hours and minutes, so tick on each minute boundary
            while !Task.isCancelled {
                currentDate = Date()
                let secondsIntoMinute = currentDate.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 60)
                try? await Task.sleep(for: .seconds(60 - secondsIntoMinute))
            }
        }
        .onReceive(appState.$menuBarViewIsPresented) { isPresented in
            if isPresented {
                currentDate = Date()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemClockDidChange)) { _ in
            currentDate = Date()
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            currentDate = Date()
        }
        .task {
            Analytics.identify(userProperties: ["email": UserDefaults.standard.string(forKey: "userEmail") ?? ""])
        }
    }

    private var sortedEntries: [Entry] {
        // Compute each entry's offset once instead of on every comparison
        let now = Date()
        let entries = fetcher.entries.map { (entry: $0, offset: $0.timeDifferenceMinutes(at: now)) }

        let sorted: [(entry: Entry, offset: Int)]
        switch sortOrder {
        case .timeAscending:
            sorted = entries.sorted {
                if $0.offset == $1.offset {
                    return $0.entry.name.localizedCaseInsensitiveCompare($1.entry.name) == .orderedAscending
                }
                return $0.offset < $1.offset
            }
        case .timeDescending:
            sorted = entries.sorted {
                if $0.offset == $1.offset {
                    return $0.entry.name.localizedCaseInsensitiveCompare($1.entry.name) == .orderedDescending
                }
                return $0.offset > $1.offset
            }
        }
        return sorted.map(\.entry)
    }

    private func deleteEntry(_ entry: Entry) {
        guard let entryId = entry.id else { return }
        Task {
            do {
                try await database.deleteEntry(id: entryId)
            } catch {
                print("Can't delete entry \(error)")
            }
        }
    }
}

#Preview {
    MainView()
        .frame(width: 400, height: 400)
}

struct EntryTimeSlider: View {
    @Binding var timeOffset: Double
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
                        timeOffset = newValue - Date().hour
                        if Int(newValue) != Int(previousValue) {
                            performHapticFeedback()
                        }
                        previousValue = newValue
                    }
                }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 16)
        .background(Color(NSColor.windowBackgroundColor))
    }

    private func formattedTime() -> String {
        TimeFormatting.shortTime(Date().addingTimeInterval(timeOffset * 3600))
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
