import Foundation
import Testing

@testable import MarqueeCatalog

@Suite("Charts")
struct ChartTests {
    private let entry = """
        {"im:name": {"label": "Dune: Part Two"},
         "im:image": [{"label": "https://is1-ssl.mzstatic.com/image/thumb/a/39x60bb.png"},
                      {"label": "https://is1-ssl.mzstatic.com/image/thumb/a/113x170bb.png"}],
         "summary": {"label": "Paul returns."},
         "id": {"label": "https://itunes.apple.com/us/movie/x", "attributes": {"im:id": "1722"}},
         "im:artist": {"label": "Denis Villeneuve"},
         "category": {"attributes": {"im:id": "4413", "term": "Sci-Fi & Fantasy", "label": "Sci-Fi & Fantasy"}},
         "im:releaseDate": {"label": "2024-03-01T00:00:00-07:00", "attributes": {"label": "March 1, 2024"}}}
        """

    private func items(_ json: String) throws -> [CatalogItem] {
        try JSONDecoder().decode(Chart.self, from: Data(json.utf8)).items(kind: .movie)
    }

    @Test func readsATitle() throws {
        let item = try #require(try items(#"{"feed": {"entry": [\#(entry)]}}"#).first)
        #expect(item.id == "1722")
        #expect(item.title == "Dune: Part Two")
        #expect(item.artistName == "Denis Villeneuve")
        #expect(item.genre == "Sci-Fi & Fantasy")
        #expect(item.synopsis == "Paul returns.")
        #expect(item.releaseDate != nil)
        #expect(item.rank == 1)
        #expect(item.artworkURL?.absoluteString.contains("113x170") == false, "the poster is asked for in a larger size")
    }

    @Test func ranksFollowTheOrder() throws {
        #expect(try items(#"{"feed": {"entry": [\#(entry), \#(entry)]}}"#).map(\.rank) == [1, 2])
    }

    @Test func aChartOfOneIsNotAList() throws {
        #expect(try items(#"{"feed": {"entry": \#(entry)}}"#).count == 1)
    }

    @Test func aChartCanBeEmpty() throws {
        #expect(try items(#"{"feed": {"title": {"label": "Top Movies"}}}"#).isEmpty)
    }

    @Test func anotherAnswerIsAnError() {
        #expect(throws: DecodingError.self) { try items(#"{"error": "nope"}"#) }
    }

    @Test func addressesNameTheStoreAndTheChart() {
        #expect(Store.chart(.movie).absoluteString == "https://itunes.apple.com/\(Store.country)/rss/topmovies/limit=40/json")
        #expect(Store.chart(.series).absoluteString.contains("toptvseasons"))
    }
}

@Suite("Search and lookup")
struct SearchTests {
    private func hits(_ json: String) throws -> [SearchHit] {
        try JSONDecoder().decode(SearchEnvelope.self, from: Data(#"{"results": [\#(json)]}"#.utf8)).results
    }

    private let movie = """
        {"wrapperType": "track", "kind": "feature-movie", "trackId": 7, "trackName": "Arrival", "artistName": "Denis Villeneuve",
         "trackViewUrl": "https://itunes.apple.com/us/movie/arrival/id7", "previewUrl": "https://video-ssl.itunes.apple.com/a.m4v",
         "contentAdvisoryRating": "PG-13", "longDescription": "Ships land."}
        """
    private let season = """
        {"wrapperType": "collection", "collectionType": "TV Season", "collectionId": 9, "collectionName": "Severance, Season 1",
         "collectionViewUrl": "https://itunes.apple.com/us/tv-season/id9"}
        """

    @Test func readsAMovie() throws {
        let detail = try #require(try hits(movie).first?.catalogDetail(fallbackKind: .movie))
        #expect(detail.title == "Arrival")
        #expect(detail.kind == .movie)
        #expect(detail.contentRating == "PG-13")
        #expect(detail.trailerURL?.pathExtension == "m4v")
        #expect(detail.storeURL?.lastPathComponent == "id7")
    }

    @Test func readsASeason() throws {
        let detail = try #require(try hits(season).first?.catalogDetail(fallbackKind: .series))
        #expect(detail.id == "9")
        #expect(detail.kind == .series)
        #expect(detail.trailerURL == nil)
        #expect(detail.storeURL?.lastPathComponent == "id9")
    }

    @Test func songsAreLeftOut() throws {
        let song =
            #"{"wrapperType": "track", "kind": "song", "trackId": 3, "trackName": "A", "collectionId": 4, "collectionName": "B"}"#
        #expect(try hits(song).compactMap { $0.catalogItem(assuming: .series) }.isEmpty)
    }

    @Test func aBrokenHitDoesNotHideTheOthers() throws {
        #expect(try hits(#"{"trackId": "text"}, \#(movie)"#).count == 1)
    }
}

@Suite("Formatting")
struct FormattingTests {
    @Test func generalGenresAreLeftOut() {
        #expect(CatalogFormatting.genre(from: ["Movies", "Drama"]) == "Drama")
        #expect(CatalogFormatting.genre(from: ["Movies"]) == "Movies")
        #expect(CatalogFormatting.genre(from: [" "]) == nil)
    }

    @Test func theLongTextComesFirst() {
        #expect(CatalogFormatting.synopsis("Long &amp; good", "Short") == "Long & good")
        #expect(CatalogFormatting.synopsis("", "Short") == "Short")
        #expect(CatalogFormatting.synopsis(nil, nil) == nil)
    }

    @Test func postersComeInTheSizeOfTheScreen() {
        let url = CatalogFormatting.posterURL(from: "https://is1-ssl.mzstatic.com/image/thumb/a/39x60bb.png")
        #expect(url?.lastPathComponent == "600x900bb.png")
    }
}
