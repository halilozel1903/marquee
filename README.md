# Marquee

[![CI](https://github.com/halilozel1903/marquee/actions/workflows/ci.yml/badge.svg)](https://github.com/halilozel1903/marquee/actions/workflows/ci.yml)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)
![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-0A84FF)
![tvOS 17+](https://img.shields.io/badge/tvOS-17%2B-000000?logo=apple&logoColor=white)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

The movie and series charts of the Apple store on your Apple TV, with search and trailers. No account and no API key.

<!-- shots -->

## Features

- **Home** has the top movies and the top series in two rails. **Movies** and **Series** show the full charts.
- **Search** finds movies and series together while you type.
- The page of a title has the poster, the credit, the genre, the release date, the rating and the story. Play the trailer there, or open the title in the store.
- The charts come from the store of the region that is set on the Apple TV.
- Every list has its own state for loading, for nothing found and for a failed request, with a button to try again.
- Made for the remote: large posters, a gold edge around the one in focus, and VoiceOver labels.

## Run it

Open `Marquee.xcodeproj` in Xcode 16 or later, choose an **Apple TV** simulator and press Run. For a real Apple TV, choose your team in Signing & Capabilities.

<details>
<summary>There is no Apple TV simulator in the list</summary>

1. Open **Xcode → Settings → Components** and download tvOS.
2. Open **Window → Devices and Simulators → Simulators** and press **+**.
3. Choose an Apple TV as the device type.

</details>

## How it is built

| Part | What is in it |
|---|---|
| [`Catalog`](Marquee/Catalog) | The client of the store and the decoders |
| [`Models`](Marquee/Models) | A title in a list and the details of a title |
| [`Screens`](Marquee/Screens) | Home, the grids, search and the page of a title |
| [`Components`](Marquee/Components) | Posters, rails and the views for loading and errors |
| [`Tests`](Tests/CatalogTests.swift) | Tests of the decoders |
| [`.github/ui-tests`](.github/ui-tests/Tests) | Tests that use the app with a remote in the simulator |

The catalog doesn't import SwiftUI views, so its tests also run on Linux:

```bash
swift test
```

## Where the data comes from

| Data | Source |
|---|---|
| Movie chart | `https://itunes.apple.com/us/rss/topmovies/limit=40/json` |
| Series chart | `https://itunes.apple.com/us/rss/toptvseasons/limit=40/json` |
| Search and details | [iTunes Search API](https://performance-partners.apple.com/search-api) |

`us` is replaced by your region. Marquee is an independent project and is not affiliated with Apple. The posters and texts belong to their owners.

## Contributing

Issues and pull requests are welcome.

If this project helps you, you can [buy me a coffee](https://www.buymeacoffee.com/halilozel1903).

## License

The code is available under the [MIT License](LICENSE).
