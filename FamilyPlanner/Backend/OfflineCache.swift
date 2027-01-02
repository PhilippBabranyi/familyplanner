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
        /// Where the answer came from, to read it again after a change. Missing in answers kept by older versions.
        var url: String?
        /// How it was asked, without the login: a change brings its own login along.
        var requestHeaders: [String: String]?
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

    /// Every kept answer, to find the ones that a change makes old.
    func entries() -> [Entry] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        return names.compactMap { name in
            guard let data = try? Data(contentsOf: directory.appendingPathComponent(name)) else { return nil }
            return try? JSONDecoder().decode(Entry.self, from: data)
        }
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

    /// True once the hint has been there for `showDelay`. Coming back to the app, the network needs a moment to
    /// wake up; a hint that would be gone again a second later is not shown at all.
    @Published private(set) var isShown = false
    /// How long the hint must last before it is shown.
    var showDelay: Duration = .milliseconds(1500)
    private var pending: Task<Void, Never>?

    func markLive() {
        staleSince = nil
        isShown = false
        pending?.cancel()
        pending = nil
    }

    func markCached(savedAt: Date) {
        // The oldest answer of this round is the one that tells how current the screen is.
        if let current = staleSince, current < savedAt { return }
        staleSince = savedAt
        guard !isShown, pending == nil else { return }
        pending = Task { [weak self] in
            guard let delay = self?.showDelay else { return }
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self, self.staleSince != nil else { return }
            self.isShown = true
            self.pending = nil
        }
    }
}

/// While the app starts it shows the kept answers at once and asks the server afterwards: reads that start inside
/// `CacheFirst.run` are answered from the kept answers only (or fail if there is none), without network and without
/// the "old state" hint. The real load follows and replaces them, so the screen is filled before it is up to date.
enum CacheFirst {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var depth = 0

    static var isActive: Bool { lock.withLock { depth > 0 } }

    static func run<T>(_ body: () async throws -> T) async rethrows -> T {
        lock.withLock { depth += 1 }
        defer { lock.withLock { depth -= 1 } }
        return try await body()
    }
}

/// Sits in front of the network for reads of the database: a good answer is kept, and if the network is not
/// reachable the kept answer is given instead.
final class OfflineFallbackProtocol: URLProtocol {
    typealias Transport = @Sendable (URLRequest) async throws -> (Data, HTTPURLResponse)

    nonisolated(unsafe) static var store = OfflineStore.standard
    nonisolated(unsafe) static var databaseHost: String?
    /// A read that fails like "no network" is tried once more after this pause before the kept answer is used:
    /// right after the app comes back to the front the connection is often not ready for a moment.
    nonisolated(unsafe) static var retryDelay: Duration = .milliseconds(600)
    nonisolated(unsafe) static var transport: Transport = { request in
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        let (data, response) = try await URLSession(configuration: configuration).data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (data, http)
    }

    private var loader: Task<Void, Never>?

    /// Only the database of our own server: reads are kept, changes bring the kept answers up to date.
    /// Logins, functions and everything else go their own way.
    override static func canInit(with request: URLRequest) -> Bool {
        guard let url = request.url, let host = databaseHost else { return false }
        return url.host == host && url.path.hasPrefix("/rest/v1/")
    }

    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        if CacheFirst.isActive, request.httpMethod ?? "GET" == "GET", let url = request.url {
            if let kept = Self.store.load(for: url),
               let response = HTTPURLResponse(
                   url: url, statusCode: kept.status, httpVersion: "HTTP/1.1", headerFields: kept.headers
               ) {
                deliver(response, kept.body)
            } else {
                client?.urlProtocol(self, didFailWithError: URLError(.resourceUnavailable))
            }
            return
        }
        var request = self.request
        // The system hands a body over as a stream; the real request needs it as data.
        if request.httpBody == nil, let stream = request.httpBodyStream {
            let body = Self.readAll(stream)
            // Setting one of the two clears the other, so the stream goes first.
            request.httpBodyStream = nil
            request.httpBody = body
        }
        let sent = request
        loader = Task { [weak self] in
            let outcome: (Data, HTTPURLResponse)?
            var failure: Error?
            do {
                outcome = try await Self.send(sent)
            } catch {
                outcome = nil
                failure = error
            }
            await self?.finish(request: sent, outcome: outcome, failure: failure)
        }
    }

    /// Reads are tried a second time if the network is not there at the first try; changes are never repeated.
    private static func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        do {
            return try await transport(request)
        } catch where (request.httpMethod ?? "GET") == "GET" && isOfflineError(error) {
            try await Task.sleep(for: retryDelay)
            return try await transport(request)
        }
    }

    private static func readAll(_ stream: InputStream) -> Data {
        var data = Data()
        if stream.streamStatus == .notOpen { stream.open() }
        defer { stream.close() }
        var buffer = [UInt8](repeating: 0, count: 4096)
        // read blocks until bytes are there; 0 means the end, a negative number an error.
        while true {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count <= 0 { break }
            data.append(buffer, count: count)
        }
        return data
    }

    override func stopLoading() { loader?.cancel() }

    private func finish(request: URLRequest, outcome: (Data, HTTPURLResponse)?, failure: Error?) async {
        guard let url = request.url else { return }
        if request.httpMethod != "GET" {
            if let (data, http) = outcome {
                if (200..<300).contains(http.statusCode) { await Self.refreshKept(after: request) }
                deliver(http, data)
            } else {
                client?.urlProtocol(self, didFailWithError: failure ?? URLError(.unknown))
            }
            return
        }
        if let (data, http) = outcome {
            if [200, 206].contains(http.statusCode) {
                let headers = http.allHeaderFields.reduce(into: [String: String]()) { result, pair in
                    if let key = pair.key as? String, let value = pair.value as? String { result[key] = value }
                }
                var asked = request.allHTTPHeaderFields ?? [:]
                for key in asked.keys where ["authorization", "apikey"].contains(key.lowercased()) {
                    asked[key] = nil
                }
                Self.store.save(
                    .init(
                        savedAt: Date(), status: http.statusCode, headers: headers, body: data,
                        url: url.absoluteString, requestHeaders: asked
                    ),
                    for: url
                )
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

    /// After a change that worked, the kept answers of the changed table are read again, so that the offline view
    /// shows what the server shows. A function call may change anything, so it refreshes everything kept.
    private static func refreshKept(after change: URLRequest) async {
        guard let changed = change.url else { return }
        let table = changed.pathComponents.last ?? ""
        let isFunction = changed.path.hasPrefix("/rest/v1/rpc/")
        let login = (change.allHTTPHeaderFields ?? [:]).filter {
            ["authorization", "apikey"].contains($0.key.lowercased())
        }
        for entry in store.entries() {
            guard let address = entry.url, let url = URL(string: address) else { continue }
            let touched = isFunction || url.path == changed.path || (!table.isEmpty && address.contains(table))
            guard touched else { continue }
            var read = URLRequest(url: url)
            read.httpMethod = "GET"
            for (key, value) in (entry.requestHeaders ?? [:]).merging(login, uniquingKeysWith: { _, new in new }) {
                read.setValue(value, forHTTPHeaderField: key)
            }
            guard let (data, http) = try? await transport(read), [200, 206].contains(http.statusCode) else { continue }
            var headers: [String: String] = [:]
            for (key, value) in http.allHeaderFields {
                if let key = key as? String, let value = value as? String { headers[key] = value }
            }
            store.save(
                .init(
                    savedAt: Date(), status: http.statusCode, headers: headers, body: data,
                    url: address, requestHeaders: entry.requestHeaders
                ),
                for: url
            )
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
