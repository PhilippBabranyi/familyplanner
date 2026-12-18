import CryptoKit
import Foundation

/// The last good answer of every read, kept on the phone. Without network the app shows these answers (with a
/// hint) instead of an empty screen or an error. Only reads of the database are kept; changes always need network.
struct OfflineStore: Sendable {
    struct Entry: Codable, Equatable {
        var savedAt: Date
        var status: Int
        var headers: [String: String]
        var body: Data
    }

    let directory: URL

    /// Inside the app's own folder, which is protected while the phone is locked.
    static var standard: OfflineStore {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return OfflineStore(directory: base.appendingPathComponent("offline-reads", isDirectory: true))
    }

    private func file(for url: URL) -> URL {
        let digest = SHA256.hash(data: Data(url.absoluteString.utf8))
        return directory.appendingPathComponent(digest.map { String(format: "%02x", $0) }.joined())
    }

    func save(_ entry: Entry, for url: URL) {
        try? FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication]
        )
        guard let data = try? JSONEncoder().encode(entry) else { return }
        try? data.write(to: file(for: url), options: .atomic)
    }

    func load(for url: URL) -> Entry? {
        guard let data = try? Data(contentsOf: file(for: url)) else { return nil }
        return try? JSONDecoder().decode(Entry.self, from: data)
    }

    /// Forgets everything, for example when somebody signs out: the next person must not see these answers.
    func clear() {
        try? FileManager.default.removeItem(at: directory)
    }
}

/// Whether what is on the screen comes from the phone's memory instead of the server.
@MainActor
final class OfflineStatus: ObservableObject {
    static let shared = OfflineStatus()

    /// When the answers that are shown were fetched, nil while everything is fresh.
    @Published private(set) var staleSince: Date?

    func markLive() { staleSince = nil }

    func markCached(savedAt: Date) {
        // The oldest answer of this round is the one that tells how current the screen is.
        if let current = staleSince, current < savedAt { return }
        staleSince = savedAt
    }
}

/// Sits in front of the network for reads of the database: a good answer is kept, and if the network is not
/// reachable the kept answer is given instead.
final class OfflineFallbackProtocol: URLProtocol {
    typealias Transport = @Sendable (URLRequest) async throws -> (Data, HTTPURLResponse)

    nonisolated(unsafe) static var store = OfflineStore.standard
    nonisolated(unsafe) static var databaseHost: String?
    nonisolated(unsafe) static var transport: Transport = { request in
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        let (data, response) = try await URLSession(configuration: configuration).data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (data, http)
    }

    private var loader: Task<Void, Never>?

    /// Only reads of the database; logins, changes and everything else go their own way.
    override static func canInit(with request: URLRequest) -> Bool {
        guard request.httpMethod == "GET", let url = request.url, let host = databaseHost else { return false }
        return url.host == host && url.path.hasPrefix("/rest/v1/")
    }

    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let request = self.request
        loader = Task { [weak self] in
            let outcome: (Data, HTTPURLResponse)?
            var failure: Error?
            do {
                outcome = try await Self.transport(request)
            } catch {
                outcome = nil
                failure = error
            }
            await self?.finish(request: request, outcome: outcome, failure: failure)
        }
    }

    override func stopLoading() { loader?.cancel() }

    private func finish(request: URLRequest, outcome: (Data, HTTPURLResponse)?, failure: Error?) async {
        guard let url = request.url else { return }
        if let (data, http) = outcome {
            if [200, 206].contains(http.statusCode) {
                let headers = http.allHeaderFields.reduce(into: [String: String]()) { result, pair in
                    if let key = pair.key as? String, let value = pair.value as? String { result[key] = value }
                }
                Self.store.save(.init(savedAt: Date(), status: http.statusCode, headers: headers, body: data), for: url)
                await OfflineStatus.shared.markLive()
            }
            deliver(http, data)
        } else if let failure, OfflineFallbackProtocol.isOfflineError(failure), let kept = Self.store.load(for: url),
                  let response = HTTPURLResponse(
                      url: url, statusCode: kept.status, httpVersion: "HTTP/1.1", headerFields: kept.headers
                  ) {
            await OfflineStatus.shared.markCached(savedAt: kept.savedAt)
            deliver(response, kept.body)
        } else {
            client?.urlProtocol(self, didFailWithError: failure ?? URLError(.unknown))
        }
    }

    private func deliver(_ response: HTTPURLResponse, _ data: Data) {
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    /// No network, or a network that does not answer.
    static func isOfflineError(_ error: Error) -> Bool {
        let codes: Set<URLError.Code> = [
            .notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotFindHost, .cannotConnectToHost,
            .dataNotAllowed, .internationalRoamingOff
        ]
        if let urlError = error as? URLError { return codes.contains(urlError.code) }
        if let underlying = (error as NSError).userInfo[NSUnderlyingErrorKey] as? Error {
            return isOfflineError(underlying)
        }
        return false
    }

    /// A session whose reads of the database fall back on the kept answers.
    static func makeSession(databaseHost: String?) -> URLSession {
        Self.databaseHost = databaseHost
        let configuration = URLSessionConfiguration.default
        configuration.protocolClasses = [OfflineFallbackProtocol.self] + (configuration.protocolClasses ?? [])
        return URLSession(configuration: configuration)
    }
}
