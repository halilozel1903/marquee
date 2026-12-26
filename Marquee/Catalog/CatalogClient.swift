import Foundation

#if canImport(FoundationNetworking)
    import FoundationNetworking  // Linux, where CI runs the tests
#endif

/// The store of the region that is set on the Apple TV.
enum Store {
    static let country = (Locale.current.region?.identifier ?? "US").lowercased()
    static let search = URL(string: "https://itunes.apple.com/search")!
    static let lookup = URL(string: "https://itunes.apple.com/lookup")!

    static var regionName: String {
        Locale(identifier: "en_US").localizedString(forRegionCode: country) ?? country.uppercased()
    }

    static func chart(_ kind: MediaKind) -> URL {
        let feed = kind == .movie ? "topmovies" : "toptvseasons"
        return URL(string: "https://itunes.apple.com/\(country)/rss/\(feed)/limit=40/json")!
    }
}

struct CatalogClient: Sendable {
    let session: URLSession

    init(session: URLSession = CatalogClient.makeSession()) {
        self.session = session
    }

    private static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 20
        return URLSession(configuration: configuration)
    }

    func topMovies() async throws -> [CatalogItem] {
        try await loadChart(.movie)
    }

    func topSeries() async throws -> [CatalogItem] {
        try await loadChart(.series)
    }

    func search(term: String) async throws -> [CatalogItem] {
        let trimmed = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        async let movies = fetchSearch(term: trimmed, media: "movie", entity: "movie", assumed: .movie)
        async let series = fetchSearch(term: trimmed, media: "tvShow", entity: "tvSeason", assumed: .series)
        var movieHits = try await movies
        var seriesHits = try await series

        // `media=movie` currently returns an empty set from the Search API.
        // The same endpoint without that filter still includes feature films.
        if movieHits.isEmpty || seriesHits.isEmpty {
            let supplemental = try await fetchSearch(term: trimmed, media: nil, entity: nil, assumed: nil)
                .filter { titleMatches($0, term: trimmed) }
            if movieHits.isEmpty {
                movieHits = supplemental.filter { $0.kind == .movie }
            }
            if seriesHits.isEmpty {
                seriesHits = supplemental.filter { $0.kind == .series }
            }
        }

        return dedupe(movieHits + seriesHits)
    }

    func detail(id: String, fallbackKind: MediaKind) async throws -> CatalogDetail {
        guard let url = lookupURL(id: id) else {
            throw CatalogError.unavailable
        }
        let data = try await fetchData(from: url)
        let envelope = try JSONDecoder().decode(SearchEnvelope.self, from: data)
        let hit = envelope.results.first { $0.matches(id: id) } ?? envelope.results.first
        guard let hit, let detail = hit.catalogDetail(fallbackKind: fallbackKind) else {
            throw CatalogError.notFound
        }
        return detail
    }

    private func loadChart(_ kind: MediaKind) async throws -> [CatalogItem] {
        let data = try await fetchData(from: Store.chart(kind))
        return dedupe(try JSONDecoder().decode(Chart.self, from: data).items(kind: kind))
    }

    private func fetchSearch(
        term: String,
        media: String?,
        entity: String?,
        assumed: MediaKind?
    ) async throws -> [CatalogItem] {
        guard let url = searchURL(term: term, media: media, entity: entity) else {
            throw CatalogError.unavailable
        }
        let data = try await fetchData(from: url)
        let envelope = try JSONDecoder().decode(SearchEnvelope.self, from: data)
        return envelope.results.compactMap { $0.catalogItem(assuming: assumed) }
    }

    private func fetchData(from url: URL) async throws -> Data {
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw CatalogError.unavailable
        }
        return data
    }

    private func searchURL(term: String, media: String?, entity: String?) -> URL? {
        var components = URLComponents(url: Store.search, resolvingAgainstBaseURL: false)
        var items = [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "country", value: Store.country),
            URLQueryItem(name: "limit", value: "50"),
        ]
        if let media {
            items.append(URLQueryItem(name: "media", value: media))
        }
        if let entity {
            items.append(URLQueryItem(name: "entity", value: entity))
        }
        components?.queryItems = items
        return components?.url
    }

    private func lookupURL(id: String) -> URL? {
        var components = URLComponents(url: Store.lookup, resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "id", value: id),
            URLQueryItem(name: "country", value: Store.country),
        ]
        return components?.url
    }

    /// Fold dotted and dotless i so a typed query still matches store titles.
    private func titleMatches(_ item: CatalogItem, term: String) -> Bool {
        let haystack = normalized("\(item.title) \(item.artistName)")
        let words = normalized(term)
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
            .filter { $0.count >= 2 }
        guard !words.isEmpty else { return false }
        return words.allSatisfy { haystack.contains($0) }
    }

    private func normalized(_ text: String) -> String {
        let lowered = text.lowercased(with: Locale(identifier: "tr_TR"))
        let folded = lowered.folding(options: .diacriticInsensitive, locale: Locale(identifier: "tr_TR"))
        return folded.replacingOccurrences(of: "ı", with: "i")
    }

    private func dedupe(_ items: [CatalogItem]) -> [CatalogItem] {
        var seen = Set<String>()
        return items.filter { seen.insert($0.id).inserted }
    }
}
