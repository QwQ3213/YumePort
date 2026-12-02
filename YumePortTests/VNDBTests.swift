import Foundation
import Testing
@testable import YumePort

struct VNDBTests {
    @Test func searchesByNameAndPaginatesWithTheOfficialKanaRequest() async throws {
        let client = makeClient()
        let page = try await client.search("  宵待  ", page: 2)
        #expect(page.more)
        let entry = try #require(page.results.first)
        #expect(entry.id == "v17")
        #expect(entry.alternateTitle == "エバー17")
        #expect(entry.releaseDate == "2002-08-29")
        #expect(entry.developers.map(\.name) == ["KID"])
        #expect(entry.cachedCoverPath == nil)
    }

    @Test func acceptsAnIDOrVNDBLinkAndRejectsOtherURLs() async throws {
        let client = makeClient()
        let idPage = try await client.search("v17")
        let linkPage = try await client.search("https://vndb.org/v17/?view=details")
        let shortLinkPage = try await client.search("www.vndb.org/v17")
        #expect(!idPage.more)
        #expect(idPage.results == linkPage.results)
        #expect(idPage.results == shortLinkPage.results)
        await #expect(throws: VNDBFailure.invalidLink) {
            try await client.search("https://vndb.org.example/v17")
        }
        await #expect(throws: VNDBFailure.invalidLink) {
            try await client.search("https://vndb.org/r17")
        }
        await #expect(throws: VNDBFailure.invalidQuery) {
            try await client.search("     ")
        }
    }

    @Test func handlesRateLimitsAndOnlyFetchesEligibleThumbnails() async throws {
        let client = makeClient()
        await #expect(throws: VNDBFailure.rateLimited) {
            try await client.search("rate limited")
        }
        let entry = try #require(try await client.search("v17").results.first)
        let data = try await client.coverData(for: entry)
        #expect(data == Self.image)

        let explicit = try Self.entry(imageSexualRating: 1.5)
        #expect(try await client.coverData(for: explicit) == nil)

        let unexpectedHost = try Self.entry(imageHost: "t.vndb.org.example")
        await #expect(throws: VNDBFailure.invalidCover) {
            try await client.coverData(for: unexpectedHost)
        }
    }

    @Test @MainActor func persistsAndRefreshesMetadataWithoutReplacingCustomFields() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let folder = root.appendingPathComponent("Novel", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data().write(to: folder.appendingPathComponent("startup.tjs"))
        let folderCover = folder.appendingPathComponent("cover.png")
        try Self.image.write(to: folderCover)

        let storage = LibraryStorage(directory: root.appendingPathComponent("Library", isDirectory: true))
        let library = GameLibrary(storage: storage)
        let game = try library.add(location: folder)
        try library.updateDetails(for: game, title: "Personal Title", notes: "Keep this note")
        let entry = try Self.entry()
        try library.setVNDBMetadata(entry, coverData: Self.image, for: game)

        let reloaded = GameLibrary(storage: storage)
        let linked = try #require(reloaded.games.first)
        let cached = try #require(linked.coverURL)
        #expect(linked.vndb?.id == entry.id)
        #expect(linked.vndb?.cachedCoverPath == cached.path)
        #expect(linked.displayTitle == "Personal Title")
        #expect(linked.notes == "Keep this note")
        #expect(linked.searchText.contains("Ebaa Sebuntiin"))
        #expect(cached != folderCover)

        let custom = root.appendingPathComponent("custom.png")
        try Self.image.write(to: custom)
        try reloaded.setCover(custom, for: linked)
        let customCover = try #require(reloaded.games.first?.coverURL)
        #expect(customCover != cached)

        let refresh = try Self.entry(title: "Updated Title")
        try reloaded.setVNDBMetadata(refresh, for: linked)
        #expect(reloaded.games.first?.vndb?.title == "Updated Title")
        #expect(reloaded.games.first?.vndb?.cachedCoverPath == cached.path)
        #expect(reloaded.games.first?.coverURL == customCover)

        let reclassified = try Self.entry(title: "Updated Title", imageSexualRating: 1)
        try reloaded.setVNDBMetadata(reclassified, for: linked)
        #expect(reloaded.games.first?.vndb?.cachedCoverPath == nil)
        #expect(!FileManager.default.fileExists(atPath: cached.path))

        try reloaded.setVNDBMetadata(nil, for: linked)
        let unlinked = try #require(GameLibrary(storage: storage).games.first)
        #expect(unlinked.vndb == nil)
        #expect(unlinked.displayTitle == "Personal Title")
        #expect(unlinked.coverURL == customCover)
        #expect(FileManager.default.fileExists(atPath: folderCover.path))
    }

    fileprivate static let image = Data(base64Encoded:
        "iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAEElEQVR4nGP4nyAIRAwQCgAsBgXBv5yg3QAAAABJRU5ErkJggg=="
    )!

    private static func entry(
        title: String = "Ever17",
        imageHost: String = "t.vndb.org",
        imageSexualRating: Double = 0
    ) throws -> VNDBMetadata {
        try JSONDecoder().decode(VNDBMetadata.self, from: entryData(
            title: title,
            imageHost: imageHost,
            imageSexualRating: imageSexualRating
        ))
    }

    fileprivate static func entryData(
        title: String = "Ever17",
        imageHost: String = "t.vndb.org",
        imageSexualRating: Double = 0
    ) throws -> Data {
        try JSONSerialization.data(withJSONObject: [
            "id": "v17",
            "title": title,
            "alttitle": "エバー17",
            "aliases": ["Ebaa Sebuntiin"],
            "released": "2002-08-29",
            "description": "Sample metadata fixture.",
            "developers": [["name": "KID"]],
            "image": ["thumbnail": "https://\(imageHost)/cv/test.jpg", "sexual": imageSexualRating]
        ])
    }

    private func makeClient() -> VNDBClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [VNDBTestProtocol.self]
        return VNDBClient(session: URLSession(configuration: configuration), minimumInterval: .zero)
    }
}

private final class VNDBTestProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        do {
            let (status, contentType, body) = try responseContents()
            guard let url = request.url, let response = HTTPURLResponse(
                url: url, statusCode: status, httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": contentType, "Content-Length": String(body.count)]
            ) else { throw URLError(.badServerResponse) }
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: body)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    private func responseContents() throws -> (Int, String, Data) {
        if request.url?.absoluteString == "https://t.vndb.org/cv/test.jpg", request.httpMethod == "GET" {
            return (200, "image/png", VNDBTests.image)
        }
        guard request.url?.absoluteString == "https://api.vndb.org/kana/vn",
              request.httpMethod == "POST",
              let values = try JSONSerialization.jsonObject(with: requestBody()) as? [String: Any],
              let filters = values["filters"] as? [String],
              values["results"] as? Int == 10,
              request.value(forHTTPHeaderField: "Content-Type") == "application/json",
              request.value(forHTTPHeaderField: "User-Agent")?.hasPrefix("YumePort/") == true else {
            throw URLError(.badURL)
        }
        let more: Bool
        switch filters {
        case ["id", "=", "v17"] where values["sort"] as? String == "id" && values["page"] as? Int == 1:
            more = false
        case ["search", "=", "宵待"] where values["sort"] as? String == "searchrank" && values["page"] as? Int == 2:
            more = true
        case ["search", "=", "rate limited"]:
            return (429, "application/json", Data())
        default:
            throw URLError(.badURL)
        }
        let entry = try JSONSerialization.jsonObject(with: VNDBTests.entryData())
        return (200, "application/json", try JSONSerialization.data(withJSONObject: [
            "results": [entry], "more": more
        ]))
    }

    private func requestBody() -> Data {
        if let data = request.httpBody { return data }
        guard let stream = request.httpBodyStream else { return Data() }
        stream.open()
        defer { stream.close() }
        var bytes = Data()
        var buffer = [UInt8](repeating: 0, count: 256)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            bytes.append(contentsOf: buffer.prefix(count))
        }
        return bytes
    }
}
