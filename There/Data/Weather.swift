import AppKit
import CoreLocation
import Security

enum WeatherProvider: String, CaseIterable {
    case off = "Off"
    case meteo = "Open-Meteo"
    case openWeather = "OpenWeather"
    case weatherAPI = "WeatherAPI"

    var needsKey: Bool { self == .openWeather || self == .weatherAPI }

    var website: URL? {
        switch self {
        case .off: return nil
        case .meteo: return URL(string: "https://open-meteo.com/")
        case .openWeather: return URL(string: "https://openweathermap.org/")
        case .weatherAPI: return URL(string: "https://www.weatherapi.com/")
        }
    }

    func request(for coordinate: CLLocationCoordinate2D, key: String) throws -> URLRequest {
        guard !needsKey || !key.isEmpty else { throw URLError(.userAuthenticationRequired) }
        let latitude = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), coordinate.latitude)
        let longitude = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), coordinate.longitude)
        let endpoint: String
        let parameters: [String: String]
        switch self {
        case .off: throw URLError(.cancelled)
        case .meteo:
            endpoint = "https://api.open-meteo.com/v1/forecast"
            parameters = ["latitude": latitude, "longitude": longitude, "current": "temperature_2m,weather_code"]
        case .openWeather:
            endpoint = "https://api.openweathermap.org/data/2.5/weather"
            parameters = ["lat": latitude, "lon": longitude, "units": "metric", "appid": key]
        case .weatherAPI:
            endpoint = "https://api.weatherapi.com/v1/current.json"
            parameters = ["q": "\(latitude),\(longitude)", "key": key]
        }
        var components = URLComponents(string: endpoint)
        components?.queryItems = parameters.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = components?.url else { throw URLError(.badURL) }
        return URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
    }

    func decode(_ data: Data) throws -> WeatherSummary {
        struct Meteo: Decodable {
            struct Current: Decodable { let temperature_2m: Double; let weather_code: Int }
            let current: Current
        }
        struct OpenWeather: Decodable {
            struct Main: Decodable { let temp: Double }
            struct Weather: Decodable { let description: String }
            let main: Main
            let weather: [Weather]
        }
        struct WeatherAPI: Decodable {
            struct Condition: Decodable { let text: String }
            struct Current: Decodable { let temp_c: Double; let condition: Condition }
            let current: Current
        }
        let decoder = JSONDecoder()
        switch self {
        case .off: throw URLError(.cancelled)
        case .meteo:
            let current = try decoder.decode(Meteo.self, from: data).current
            let condition: String
            switch current.weather_code {
            case 0, 1: condition = "Clear"
            case 2, 3: condition = "Cloudy"
            case 45, 48: condition = "Fog"
            case 51...55: condition = "Drizzle"
            case 56, 57, 66, 67: condition = "Freezing rain"
            case 61...65, 80...82: condition = "Rain"
            case 71...77, 85, 86: condition = "Snow"
            case 95...99: condition = "Thunderstorms"
            default: condition = ""
            }
            return WeatherSummary(celsius: current.temperature_2m, condition: condition)
        case .openWeather:
            let result = try decoder.decode(OpenWeather.self, from: data)
            return WeatherSummary(celsius: result.main.temp, condition: result.weather.first?.description ?? "")
        case .weatherAPI:
            let current = try decoder.decode(WeatherAPI.self, from: data).current
            return WeatherSummary(celsius: current.temp_c, condition: current.condition.text)
        }
    }

    private var keyQuery: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: (Bundle.main.bundleIdentifier ?? "pm.there.There") + ".weather",
         kSecAttrAccount as String: rawValue]
    }

    func apiKey() throws -> String {
        guard needsKey else { return "" }
        var query = keyQuery
        query[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data, let key = String(data: data, encoding: .utf8), !key.isEmpty
        else { throw URLError(.userAuthenticationRequired) }
        return key
    }

    func storeKey(_ key: String) throws {
        guard needsKey else { return }
        guard !key.isEmpty else {
            _ = try apiKey()
            return
        }
        let value = [kSecValueData as String: Data(key.utf8)]
        var status = SecItemUpdate(keyQuery as CFDictionary, value as CFDictionary)
        if status == errSecItemNotFound {
            var item = keyQuery
            item[kSecValueData as String] = Data(key.utf8)
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw URLError(.cannotCreateFile) }
    }
}

enum TemperatureUnit: String, CaseIterable {
    case automatic, celsius, fahrenheit

    static let storageKey = "temperatureUnit"

    /// The unit the Mac's region uses for weather: °F in the US, °C elsewhere.
    static var regional: UnitTemperature {
        Locale.current.measurementSystem == .us ? .fahrenheit : .celsius
    }

    var unit: UnitTemperature {
        switch self {
        case .automatic: return Self.regional
        case .celsius: return .celsius
        case .fahrenheit: return .fahrenheit
        }
    }

    var title: String {
        switch self {
        case .automatic: return "Automatic (\(Self.regional == .fahrenheit ? "°F" : "°C"))"
        case .celsius: return "Celsius (°C)"
        case .fahrenheit: return "Fahrenheit (°F)"
        }
    }
}

struct WeatherSummary: Equatable {
    let celsius: Double
    let condition: String

    func temperature(in unit: TemperatureUnit = .automatic) -> String {
        Measurement(value: celsius, unit: UnitTemperature.celsius)
            .converted(to: unit.unit)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided,
                                    numberFormatStyle: .number.precision(.fractionLength(0))))
    }

    func label(in unit: TemperatureUnit = .automatic) -> String {
        let temperature = temperature(in: unit)
        return condition.isEmpty ? temperature : "\(temperature) \(condition)"
    }
}

struct WeatherCity: Hashable {
    let city: String
    let zone: String

    init?(_ entry: Entry) {
        guard !entry.city.isEmpty, !TimeZoneSearchIndex.isAbbreviationOrOffset(entry.city),
              !entry.timezoneIdentifier.hasPrefix("Etc/"), TimeZone(identifier: entry.timezoneIdentifier) != nil else { return nil }
        city = entry.city
        zone = entry.timezoneIdentifier
    }

    fileprivate init(city: String, zone: String) {
        self.city = city
        self.zone = zone
    }

    fileprivate var storageKey: String { city + "\n" + zone }

    func coordinates() async throws -> CLLocationCoordinate2D {
        let address = city.hasSuffix(", " + String(zone.prefix { $0 != "/" }))
            ? String(city.prefix { $0 != "," }) : city
        let places = try await CLGeocoder().geocodeAddressString(address)
        // Match the saved zone, so Paris, Texas never stands in for Paris,
        // France. Compare rules, not names: a clock saved as Europe/Kiev
        // must still match Europe/Kyiv.
        guard let expected = TimeZone(identifier: zone),
              let location = places.first(where: { $0.timeZone?.hasSameRules(as: expected) == true })?.location else {
            throw URLError(.cannotFindHost)
        }
        return location.coordinate
    }
}

@MainActor
final class WeatherStore: ObservableObject {
    @Published private(set) var provider = WeatherProvider(rawValue: UserDefaults.standard.string(forKey: "weatherProvider") ?? "") ?? .off
    @Published private(set) var status = ""
    @Published private(set) var loading = false
    @Published private var conditions: [WeatherCity: WeatherSummary] = [:]
    private var cities = Set<WeatherCity>()
    /// Cities a cancelled refresh didn't reach. The next refresh picks them up.
    private var unfinished = Set<WeatherCity>()
    /// Kept across launches: Apple throttles geocoding, and looking up every
    /// city at each launch made weather fail for longer lists.
    private var locations: [WeatherCity: CLLocationCoordinate2D] = WeatherStore.loadLocations() {
        didSet { saveLocations() }
    }
    private var refreshTask: Task<Void, Never>?
    private var timer: Timer?
    private let session = URLSession(configuration: .ephemeral)

    func summary(for entry: Entry) -> WeatherSummary? {
        guard provider != .off, let city = WeatherCity(entry) else { return nil }
        return conditions[city]
    }

    func update(_ entries: [Entry]) {
        let updated = Set(entries.compactMap(WeatherCity.init))
        guard updated != cities else { return }
        cities = updated
        locations = locations.filter { cities.contains($0.key) }
        conditions = conditions.filter { cities.contains($0.key) }
        refresh(onlyMissing: true)
    }

    func configure(_ selected: WeatherProvider, key: String) throws {
        try selected.storeKey(key.trimmingCharacters(in: .whitespacesAndNewlines))
        provider = selected
        UserDefaults.standard.set(selected.rawValue, forKey: "weatherProvider")
        conditions.removeAll()
        if selected == .off { locations.removeAll() }
        refresh()
    }

    private nonisolated static let locationsKey = "weatherLocations"

    private nonisolated static func loadLocations() -> [WeatherCity: CLLocationCoordinate2D] {
        let stored = UserDefaults.standard.dictionary(forKey: locationsKey) as? [String: [Double]] ?? [:]
        var locations: [WeatherCity: CLLocationCoordinate2D] = [:]
        for (key, value) in stored {
            let parts = key.split(separator: "\n", maxSplits: 1).map(String.init)
            guard parts.count == 2, value.count == 2 else { continue }
            locations[WeatherCity(city: parts[0], zone: parts[1])] = CLLocationCoordinate2D(latitude: value[0], longitude: value[1])
        }
        return locations
    }

    private func saveLocations() {
        guard !locations.isEmpty else {
            UserDefaults.standard.removeObject(forKey: Self.locationsKey)
            return
        }
        let stored = Dictionary(uniqueKeysWithValues: locations.map { ($0.key.storageKey, [$0.value.latitude, $0.value.longitude]) })
        UserDefaults.standard.set(stored, forKey: Self.locationsKey)
    }

    static func nextSync(after date: Date, calendar: Calendar = .current) -> Date? {
        calendar.nextDate(after: date, matching: DateComponents(hour: 8, minute: 0), matchingPolicy: .nextTime)
    }

    func schedule() {
        timer?.invalidate()
        guard provider != .off, !cities.isEmpty, let next = Self.nextSync(after: Date()) else { return }
        let timer = Timer(fire: next, interval: 0, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        timer.tolerance = 60
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func refresh(onlyMissing: Bool = false) {
        refreshTask?.cancel()
        schedule()
        loading = false
        status = ""
        guard provider != .off else {
            unfinished.removeAll()
            return
        }
        guard !cities.isEmpty else {
            status = "Add a city to see weather."
            return
        }
        // A list change restarts the refresh. Carry over the cities a
        // cancelled "Sync Weather Now" hadn't reached yet.
        let requested = onlyMissing ? cities.filter { conditions[$0] == nil } : cities
        let pending = requested.union(unfinished).intersection(cities)
        unfinished = pending
        guard !pending.isEmpty else { return }
        loading = true
        refreshTask = Task { [provider] in
            defer { if !Task.isCancelled { loading = false } }
            guard let key = try? provider.apiKey() else {
                status = "Enter an API key in Weather settings."
                unfinished.removeAll()
                return
            }
            for city in pending {
                guard !Task.isCancelled else { return }
                do {
                    if locations[city] == nil {
                        let coordinate = try await city.coordinates()
                        try Task.checkCancellation()
                        locations[city] = coordinate
                    }
                    guard let coordinate = locations[city] else { continue }
                    let request = try provider.request(for: coordinate, key: key)
                    let (data, response) = try await session.data(for: request)
                    try Task.checkCancellation()
                    guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                    conditions[city] = try provider.decode(data)
                } catch {
                    guard !Task.isCancelled else { return }
                    conditions[city] = nil
                }
                unfinished.remove(city)
            }
            // Count every city, including ones an earlier refresh couldn't update.
            let missing = cities.filter { conditions[$0] == nil }.count
            status = missing == 0 ? "Updated at \(TimeFormatting.shortTime(Date()))." : "Weather unavailable for \(missing) of \(cities.count) locations."
        }
    }
}
