import Combine
import Foundation
import GRDB

enum SortOrder {
    case timeAscending
    case timeDescending
}

final class Fetcher: ObservableObject {
    @Published var entries: [Entry] = []
    private var observation: AnyCancellable?

    init(database: AppDatabase = .shared) {
        // `.immediate` delivers the first value synchronously and every value
        // on the main thread, so entries are there before the first render.
        observation = ValueObservation.tracking { db in
            try Entry.fetchAll(db)
        }
        .publisher(in: database.dbWriter, scheduling: .immediate)
        .sink(
            receiveCompletion: { completion in
                if case let .failure(error) = completion {
                    print("Failed to observe entries \(error)")
                }
            },
            receiveValue: { [weak self] entries in
                self?.entries = entries
            }
        )
    }
}
