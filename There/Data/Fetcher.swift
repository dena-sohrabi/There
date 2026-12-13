import Combine
import Foundation
import GRDB

enum SortOrder: String {
    case timeAscending
    case timeDescending
    case manual
}

final class Fetcher: ObservableObject {
    @Published private(set) var entries: [Entry] = []
    @Published private(set) var failed = false
    private var observation: AnyCancellable?
    let database: AppDatabase

    init(database: AppDatabase) {
        self.database = database
        observe(database)
    }

    func observe(_ database: AppDatabase) {
        failed = false
        // `.immediate` delivers the first value synchronously and every value
        // on the main thread, so entries are there before the first render.
        observation = ValueObservation.tracking { db in
            try Entry.fetchAll(db)
        }
        .publisher(in: database.dbWriter, scheduling: .immediate)
        .sink(
            receiveCompletion: { [weak self] completion in
                if case .failure = completion {
                    self?.failed = true
                }
            },
            receiveValue: { [weak self] entries in
                self?.entries = entries
            }
        )
    }
}
