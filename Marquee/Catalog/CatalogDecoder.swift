import Foundation

enum CatalogFormatting {
    static func genre(from names: [String]) -> String? {
        let generic: Set<String> = [
            "movie", "movies", "film", "films",
            "tv show", "tv shows", "tv season", "tv seasons", "all",
        ]
        let cleaned =
            names
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let specific = cleaned.filter { !generic.contains($0.lowercased()) }
        let chosen = specific.isEmpty ? cleaned : specific
        let text = chosen.prefix(2).joined(separator: " · ")
        return text.isEmpty ? nil : text
    }

    static func date(from raw: String?) -> Date? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: trimmed) {
            return date
        }
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: trimmed) {
            return date
        }

        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: String(trimmed.prefix(10)))
    }

    static func display(date: Date) -> String {
        date.formatted(
            Date.FormatStyle(date: .long, time: .omitted)
                .locale(Locale(identifier: "en_US"))
        )
    }

    static func posterURL(from raw: String?) -> URL? {
        guard var raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        if let regex = try? NSRegularExpression(pattern: #"\d+x\d+bb"#) {
            let range = NSRange(raw.startIndex..<raw.endIndex, in: raw)
            if let match = regex.matches(in: raw, range: range).last,
                let swiftRange = Range(match.range, in: raw)
            {
                raw.replaceSubrange(swiftRange, with: "600x900bb")
            }
        }
        return URL(string: raw)
    }

    static func synopsis(_ long: String?, _ short: String?) -> String? {
        let preferred = (long?.isEmpty == false) ? long : short
        guard let preferred else { return nil }
        let cleaned = plain(preferred)
        return cleaned.isEmpty ? nil : cleaned
    }

    static func plain(_ raw: String) -> String {
        raw
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// A chart of the iTunes RSS feeds.
struct Chart: Decodable {
    let entries: [ChartEntry]

    init(from decoder: Decoder) throws {
        let feed = try decoder.container(keyedBy: CodingKeys.self).nestedContainer(keyedBy: CodingKeys.self, forKey: .feed)
        // With one title, the feed has an object in place of the list. With none, it has nothing.
        if let one = try? feed.decode(ChartEntry.self, forKey: .entry) {
            entries = [one]
        } else {
            entries = try feed.decodeIfPresent([ChartEntry].self, forKey: .entry) ?? []
        }
    }

    func items(kind: MediaKind) -> [CatalogItem] {
        entries.enumerated().map { index, entry in
            CatalogItem(
                id: entry.id.attributes.id,
                title: CatalogFormatting.plain(entry.name.label),
                artistName: CatalogFormatting.plain(entry.artist?.label ?? ""),
                genre: (entry.category?.attributes.term).flatMap { CatalogFormatting.genre(from: [$0]) },
                releaseDate: CatalogFormatting.date(from: entry.releaseDate?.label),
                synopsis: CatalogFormatting.synopsis(entry.summary?.label, nil),
                // The last picture is the largest.
                artworkURL: CatalogFormatting.posterURL(from: entry.images?.last?.label),
                kind: kind,
                rank: index + 1
            )
        }
    }

    private enum CodingKeys: String, CodingKey {
        case feed, entry
    }
}

struct ChartEntry: Decodable {
    struct Text: Decodable {
        let label: String
    }

    struct Identifier: Decodable {
        struct Attributes: Decodable {
            let id: String

            enum CodingKeys: String, CodingKey {
                case id = "im:id"
            }
        }

        let attributes: Attributes
    }

    struct Category: Decodable {
        struct Attributes: Decodable {
            let term: String
        }

        let attributes: Attributes
    }

    let id: Identifier
    let name: Text
    let artist: Text?
    let category: Category?
    let releaseDate: Text?
    let summary: Text?
    let images: [Text]?

    enum CodingKeys: String, CodingKey {
        case id, category, summary
        case name = "im:name"
        case artist = "im:artist"
        case releaseDate = "im:releaseDate"
        case images = "im:image"
    }
}

struct SearchEnvelope: Decodable {
    let results: [SearchHit]

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let wrapped = try container.decode([FailableSearchHit].self, forKey: .results)
        results = wrapped.compactMap(\.value)
    }

    private enum CodingKeys: String, CodingKey {
        case results
    }
}

private struct FailableSearchHit: Decodable {
    let value: SearchHit?

    init(from decoder: Decoder) throws {
        value = try? SearchHit(from: decoder)
    }
}

struct SearchHit: Decodable {
    let wrapperType: String?
    let kind: String?
    let collectionType: String?
    let trackId: Int?
    let collectionId: Int?
    let trackName: String?
    let trackCensoredName: String?
    let collectionName: String?
    let collectionCensoredName: String?
    let artistName: String?
    let artworkUrl100: String?
    let primaryGenreName: String?
    let releaseDate: String?
    let longDescription: String?
    let shortDescription: String?
    let trackViewUrl: String?
    let collectionViewUrl: String?
    let contentAdvisoryRating: String?
    let previewUrl: String?

    func catalogItem(assuming assumed: MediaKind?) -> CatalogItem? {
        guard let resolved = resolvedKind(assuming: assumed) else { return nil }
        let id: String?
        let title: String?
        switch resolved {
        case .movie:
            id = trackId.map(String.init)
            title = nonempty(trackName) ?? nonempty(trackCensoredName)
        case .series:
            id = collectionId.map(String.init)
            title = nonempty(collectionName) ?? nonempty(collectionCensoredName)
        }
        guard let id, let title else { return nil }
        return CatalogItem(
            id: id,
            title: CatalogFormatting.plain(title),
            artistName: CatalogFormatting.plain(artistName ?? ""),
            genre: primaryGenreName.flatMap { CatalogFormatting.genre(from: [$0]) },
            releaseDate: CatalogFormatting.date(from: releaseDate),
            synopsis: CatalogFormatting.synopsis(longDescription, shortDescription),
            artworkURL: CatalogFormatting.posterURL(from: artworkUrl100),
            kind: resolved,
            rank: nil
        )
    }

    func catalogDetail(fallbackKind: MediaKind) -> CatalogDetail? {
        guard let item = catalogItem(assuming: fallbackKind) ?? catalogItem(assuming: nil) else {
            return nil
        }
        let storeRaw = nonempty(trackViewUrl) ?? nonempty(collectionViewUrl)
        return CatalogDetail(
            id: item.id,
            title: item.title,
            artistName: item.artistName,
            genre: item.genre,
            releaseDate: item.releaseDate,
            synopsis: item.synopsis,
            artworkURL: item.artworkURL,
            storeURL: storeRaw.flatMap(URL.init(string:)),
            trailerURL: nonempty(previewUrl).flatMap(URL.init(string:)),
            contentRating: nonempty(contentAdvisoryRating),
            kind: item.kind
        )
    }

    func matches(id: String) -> Bool {
        if let trackId, String(trackId) == id { return true }
        if let collectionId, String(collectionId) == id { return true }
        return false
    }

    private func resolvedKind(assuming assumed: MediaKind?) -> MediaKind? {
        if kind == "feature-movie" {
            return .movie
        }
        if collectionType == "TV Season" {
            return .series
        }
        if assumed == .movie,
            kind == nil,
            trackId != nil,
            nonempty(trackName) != nil || nonempty(trackCensoredName) != nil
        {
            return .movie
        }
        if assumed == .series,
            collectionId != nil,
            nonempty(collectionName) != nil || nonempty(collectionCensoredName) != nil,
            kind != "feature-movie",
            kind != "tv-episode",
            kind != "song",
            kind != "podcast"
        {
            return .series
        }
        return nil
    }

    private func nonempty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
