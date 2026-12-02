import Foundation

struct AppUpdateChecker: Sendable {
    enum Result: Equatable, Sendable {
        case current
        case available(version: String, releaseURL: URL)
        case noPublishedRelease
    }

    enum Failure: Error {
        case invalidVersion
        case invalidResponse
        case rateLimited
    }

    private static let endpoint = URL(string: "https://api.github.com/repos/QwQ3213/YumePort/releases/latest")!
    private static let releasesURL = URL(string: "https://github.com/QwQ3213/YumePort/releases/tag")!
    private let session: URLSession

    init(session: URLSession? = nil) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 12
        configuration.timeoutIntervalForResource = 15
        configuration.httpShouldSetCookies = false
        self.session = session ?? URLSession(configuration: configuration)
    }

    func check(installedVersion: String) async throws -> Result {
        guard let installed = Self.versionComponents(installedVersion) else { throw Failure.invalidVersion }
        var request = URLRequest(url: Self.endpoint, cachePolicy: .reloadIgnoringLocalCacheData)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("YumePort/\(installedVersion)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await session.data(for: request, delegate: BlockRedirects())
        guard let response = response as? HTTPURLResponse else { throw Failure.invalidResponse }
        switch response.statusCode {
        case 404:
            return .noPublishedRelease
        case 403 where response.value(forHTTPHeaderField: "X-RateLimit-Remaining") == "0":
            throw Failure.rateLimited
        case 429:
            throw Failure.rateLimited
        case 200:
            break
        default:
            throw Failure.invalidResponse
        }
        guard let release = try? JSONDecoder().decode(Release.self, from: data),
              !release.draft, !release.prerelease else { throw Failure.invalidResponse }
        let tag = release.tagName
        let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        guard let latest = Self.versionComponents(version) else { throw Failure.invalidVersion }
        let releaseURL = Self.releasesURL.appendingPathComponent(tag)
        guard release.htmlURL.absoluteString == releaseURL.absoluteString else { throw Failure.invalidResponse }
        return installed.lexicographicallyPrecedes(latest)
            ? .available(version: version, releaseURL: releaseURL)
            : .current
    }

    private static func versionComponents(_ version: String) -> [Int]? {
        let components = version.split(separator: ".", omittingEmptySubsequences: false)
        guard components.count == 3, components.allSatisfy({ part in
            !part.isEmpty && (part.count == 1 || part.first != "0") &&
                part.allSatisfy { $0.isASCII && $0.isNumber }
        }) else { return nil }
        let numbers = components.compactMap { Int($0) }
        return numbers.count == 3 ? numbers : nil
    }

    private struct Release: Decodable {
        let tagName: String
        let htmlURL: URL
        let draft: Bool
        let prerelease: Bool

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case htmlURL = "html_url"
            case draft, prerelease
        }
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
