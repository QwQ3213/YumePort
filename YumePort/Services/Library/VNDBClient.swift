import Foundation

struct VNDBMetadata: Codable, Equatable, Identifiable, Sendable {
    struct Developer: Codable, Equatable, Sendable {
        let name: String
    }

    struct Image: Codable, Equatable, Sendable {
        let thumbnail: URL
        let sexual: Double
    }

    let id: String
    let title: String
    let alternateTitle: String?
    let aliases: [String]
    let releaseDate: String?
    let summary: String?
    let developers: [Developer]
    let image: Image?
    var cachedCoverPath: String?

    var websiteURL: URL {
        URL(string: "https://vndb.org")!.appendingPathComponent(id)
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, aliases, developers, image, cachedCoverPath
        case alternateTitle = "alttitle"
        case releaseDate = "released"
        case summary = "description"
    }
}

struct VNDBSearchPage: Decodable, Sendable {
    let results: [VNDBMetadata]
    let more: Bool
}

enum VNDBFailure: LocalizedError {
    case invalidQuery
    case invalidLink
    case rateLimited
    case invalidResponse
    case entryUnavailable
    case invalidCover

    var errorDescription: String? {
        switch self {
        case .invalidQuery:
            AppLanguage.text("Enter a visual novel name, VNDB ID, or link.")
        case .invalidLink:
            AppLanguage.text("Enter a valid VNDB visual novel link.")
        case .rateLimited:
            AppLanguage.text("VNDB is receiving too many requests. Try again shortly.")
        case .invalidResponse:
            AppLanguage.text("The VNDB response could not be read.")
        case .entryUnavailable:
            AppLanguage.text("The VNDB entry is no longer available.")
        case .invalidCover:
            AppLanguage.text("The VNDB cover could not be downloaded.")
        }
    }
}

actor VNDBClient {
    static let shared = VNDBClient()

    private static let endpoint = URL(string: "https://api.vndb.org/kana/vn")!
    private let session: URLSession
    private let minimumInterval: Duration
    private let clock = ContinuousClock()
    private var nextSearch: ContinuousClock.Instant?

    init(session: URLSession? = nil, minimumInterval: Duration = .milliseconds(1_600)) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 25
        configuration.httpShouldSetCookies = false
        self.session = session ?? URLSession(configuration: configuration)
        self.minimumInterval = minimumInterval
    }

    func search(_ query: String, page: Int = 1) async throws -> VNDBSearchPage {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty, query.count <= 200, page > 0 else { throw VNDBFailure.invalidQuery }
        let entryID = try Self.identifier(query)
        let body = SearchRequest(
            filters: [entryID == nil ? "search" : "id", "=", entryID ?? query],
            sort: entryID == nil ? "searchrank" : "id",
            page: page
        )
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONEncoder().encode(body)

        while let nextSearch, clock.now < nextSearch {
            try await clock.sleep(until: nextSearch)
        }
        try Task.checkCancellation()
        nextSearch = clock.now.advanced(by: minimumInterval)

        let data = try await fetch(request, limit: 4 * 1_024 * 1_024, mimeTypes: ["application/json"])
        guard let result = try? JSONDecoder().decode(VNDBSearchPage.self, from: data) else {
            throw VNDBFailure.invalidResponse
        }
        return result
    }

    func coverData(for metadata: VNDBMetadata) async throws -> Data? {
        guard let image = metadata.image, image.sexual < 1 else { return nil }
        let url = image.thumbnail
        guard url.scheme == "https", url.host == "t.vndb.org", url.port == nil,
              url.user == nil, url.password == nil else { throw VNDBFailure.invalidCover }
        return try await fetch(
            URLRequest(url: url), limit: 2 * 1_024 * 1_024,
            mimeTypes: ["image/jpeg", "image/png", "image/webp"]
        )
    }

    private func fetch(_ input: URLRequest, limit: Int, mimeTypes: Set<String>) async throws -> Data {
        var request = input
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "development"
        request.setValue("YumePort/\(version)", forHTTPHeaderField: "User-Agent")
        let (bytes, response) = try await session.bytes(for: request, delegate: BlockRedirects())
        guard let http = response as? HTTPURLResponse else { throw VNDBFailure.invalidResponse }
        if http.statusCode == 429 { throw VNDBFailure.rateLimited }
        guard (200..<300).contains(http.statusCode),
              http.mimeType.map(mimeTypes.contains) == true,
              response.expectedContentLength <= Int64(limit) else { throw VNDBFailure.invalidResponse }

        var data = Data()
        if response.expectedContentLength > 0 {
            data.reserveCapacity(Int(response.expectedContentLength))
        }
        for try await byte in bytes {
            guard data.count < limit else { throw VNDBFailure.invalidResponse }
            data.append(byte)
        }
        return data
    }

    private static func identifier(_ input: String) throws -> String? {
        func validID(_ value: String) -> Bool {
            let digits = value.dropFirst()
            guard value.first == "v", let firstDigit = digits.first, firstDigit != "0" else {
                return false
            }
            return digits.allSatisfy { $0.isASCII && $0.isNumber }
        }

        if validID(input) { return input }
        let lowercased = input.lowercased()
        let hasScheme = input.contains("://")
        guard hasScheme || lowercased.hasPrefix("vndb.org/") || lowercased.hasPrefix("www.vndb.org/") else {
            return nil
        }
        let candidate = hasScheme ? input : "https://\(input)"
        guard let components = URLComponents(string: candidate),
              let scheme = components.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = components.host?.lowercased(), ["vndb.org", "www.vndb.org"].contains(host),
              components.user == nil, components.password == nil, components.port == nil else {
            throw VNDBFailure.invalidLink
        }
        let path = components.path
        guard path.hasPrefix("/") else { throw VNDBFailure.invalidLink }
        var id = String(path.dropFirst())
        if id.hasSuffix("/") { id.removeLast() }
        guard validID(id) else { throw VNDBFailure.invalidLink }
        return id
    }

    private struct SearchRequest: Encodable {
        let filters: [String]
        let fields = "title,alttitle,aliases,released,description,developers.name,image.thumbnail,image.sexual"
        let sort: String
        let results = 10
        let page: Int
    }

    private final class BlockRedirects: NSObject, URLSessionTaskDelegate {
        func urlSession(
            _ session: URLSession,
            task: URLSessionTask,
            willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest,
            completionHandler: @escaping @Sendable (URLRequest?) -> Void
        ) {
            completionHandler(nil)
        }
    }
}
