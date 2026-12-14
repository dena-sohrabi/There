import SwiftUI

struct ContentView: View {
    @EnvironmentObject var router: Router
    var body: some View {
        switch router.activeRoute {
        case .mainView:
            MainView()
                .transition(.asymmetric(insertion: .push(from: .leading), removal: .push(from: .trailing)))
        case .addTimezone:
            AddTimezone()
                .transition(.asymmetric(insertion: .push(from: .trailing), removal: .push(from: .leading)))
        case let .editTimeZone(entryId):
            EditTimeZoneView(entryId: entryId)
                .transition(.asymmetric(insertion: .push(from: .trailing), removal: .push(from: .leading)))
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(Router())
        .environmentObject(AppState())
        .environmentObject(Fetcher(database: .preview))
        .environmentObject(WeatherStore())
        .frame(width: 300, height: 400)
}
