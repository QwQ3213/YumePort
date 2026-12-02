import Foundation
import Testing
@testable import YumePort

struct AppUpdateCheckerTests {
    @Test func comparesPublishedVersionsNumerically() async throws {
        let checker = makeChecker()
        let result = try await checker.check(installedVersion: "1.2.0")
        #expect(result == .available(
            version: "1.10.0",
            releaseURL: URL(string: "https://github.com/QwQ3213/YumePort/releases/tag/v1.10.0")!
        ))
        #expect(try await checker.check(installedVersion: "1.10.0") == .current)
        #expect(try await checker.check(installedVersion: "2.0.0") == .current)
    }

    @Test func handlesAnUnpublishedReleaseAndGitHubRateLimiting() async throws {
        let checker = makeChecker()
        #expect(try await checker.check(installedVersion: "0.0.1") == .noPublishedRelease)
        await #expect(throws: AppUpdateChecker.Failure.rateLimited) {
            try await checker.check(installedVersion: "0.0.2")
        }
    }

    @Test func rejectsUntrustedLinksAndUnstableOrInvalidVersions() async {
        let checker = makeChecker()
        await #expect(throws: AppUpdateChecker.Failure.invalidResponse) {
            try await checker.check(installedVersion: "0.0.3")
        }
        await #expect(throws: AppUpdateChecker.Failure.invalidResponse) {
            try await checker.check(installedVersion: "0.0.4")
        }
        await #expect(throws: AppUpdateChecker.Failure.invalidVersion) {
            try await checker.check(installedVersion: "v1.invalid")
        }
    }

    private func makeChecker() -> AppUpdateChecker {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ReleaseTestProtocol.self]
        return AppUpdateChecker(session: URLSession(configuration: configuration))
    }
}

private final class ReleaseTestProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        do {
            guard let url = request.url,
                  url.absoluteString == "https://api.github.com/repos/QwQ3213/YumePort/releases/latest",
                  request.httpMethod == "GET",
                  request.value(forHTTPHeaderField: "Accept") == "application/vnd.github+json",
                  let version = request.value(forHTTPHeaderField: "User-Agent") else { throw URLError(.badURL) }
            var status = 200
            var headers = ["Content-Type": "application/json"]
            var release: [String: Any] = [
                "tag_name": "v1.10.0",
                "draft": false,
                "prerelease": false,
                "html_url": "https://github.com/QwQ3213/YumePort/releases/tag/v1.10.0"
            ]
            switch version {
            case "YumePort/0.0.1":
                status = 404
            case "YumePort/0.0.2":
                status = 403
                headers["X-RateLimit-Remaining"] = "0"
            case "YumePort/0.0.3":
                release["html_url"] = "https://github.com.example/QwQ3213/YumePort/releases/tag/v1.10.0"
            case "YumePort/0.0.4":
                release["prerelease"] = true
            default:
                break
            }
            guard let response = HTTPURLResponse(
                url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers
            ) else { throw URLError(.badServerResponse) }
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: try JSONSerialization.data(withJSONObject: release))
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
