import Foundation

enum DiscoveryConfig {
    static let browseTimeout: TimeInterval = 3
    static let resolveTimeout: TimeInterval = 2
    static let healthTimeout: TimeInterval = 1.5
    static let lanProbeTimeout: TimeInterval = 1.2
    static let cacheMaxAge: TimeInterval = 600
    static let cacheKey = "geonexis.apiBaseURL"
    static let cacheUpdatedAtKey = "geonexis.apiBaseURL.updatedAt"
    static let manualHostKey = "geonexis.apiManualHost"
}

enum BackendDiscoveryError: LocalizedError {
    case notFound
    case timeout

    var errorDescription: String? {
        switch self {
        case .notFound:
            return "Could not find the Geonexis backend on your local network."
        case .timeout:
            return "Timed out searching for the backend."
        }
    }
}

/// Resolves the dev backend via Bonjour (`_geonexis._tcp`) with health-check + cache.
actor BackendDiscovery {
    static let shared = BackendDiscovery()

    private var cachedBaseURL: URL?
    private var inFlight: Task<URL, Error>?

    nonisolated var lastResolvedBaseURL: URL? {
        UserDefaults.standard.string(forKey: DiscoveryConfig.cacheKey).flatMap(URL.init(string:))
    }

    /// Starts discovery in the background so the first API call is faster.
    nonisolated func prewarm() {
        Task { _ = try? await self.baseURL() }
    }

    func baseURL(forceRefresh: Bool = false) async throws -> URL {
        #if targetEnvironment(simulator)
        return Self.simulatorURL
        #else
        if !forceRefresh, let fast = fastCachedURL() {
            return fast
        }

        if !forceRefresh, let stored = storedURL() {
            remember(stored)
            return stored
        }

        clearStoredCache()

        if let task = inFlight {
            return try await task.value
        }

        let task = Task { try await self.discoverBackend() }
        inFlight = task
        defer { inFlight = nil }

        let url = try await task.value
        remember(url)
        return url
        #endif
    }

    func invalidateCache() {
        cachedBaseURL = nil
        clearStoredCache()
    }

    func setManualHost(_ host: String?) {
        let trimmed = host?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if trimmed.isEmpty {
            UserDefaults.standard.removeObject(forKey: DiscoveryConfig.manualHostKey)
        } else {
            UserDefaults.standard.set(trimmed, forKey: DiscoveryConfig.manualHostKey)
        }
        invalidateCache()
    }

    nonisolated var manualHost: String? {
        UserDefaults.standard.string(forKey: DiscoveryConfig.manualHostKey)
    }

    private func fastCachedURL() -> URL? {
        if let cachedBaseURL {
            return cachedBaseURL
        }
        guard let stored = storedURL(), cacheIsFresh else { return nil }
        cachedBaseURL = stored
        return stored
    }

    private func storedURL() -> URL? {
        UserDefaults.standard.string(forKey: DiscoveryConfig.cacheKey).flatMap(URL.init(string:))
    }

    private var cacheIsFresh: Bool {
        let updatedAt = UserDefaults.standard.double(forKey: DiscoveryConfig.cacheUpdatedAtKey)
        guard updatedAt > 0 else { return false }
        return Date().timeIntervalSince1970 - updatedAt < DiscoveryConfig.cacheMaxAge
    }

    private func remember(_ url: URL) {
        cachedBaseURL = url
        UserDefaults.standard.set(url.absoluteString, forKey: DiscoveryConfig.cacheKey)
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: DiscoveryConfig.cacheUpdatedAtKey)
    }

    private func clearStoredCache() {
        cachedBaseURL = nil
        UserDefaults.standard.removeObject(forKey: DiscoveryConfig.cacheKey)
        UserDefaults.standard.removeObject(forKey: DiscoveryConfig.cacheUpdatedAtKey)
    }

    private static var simulatorURL: URL {
        URL(string: "http://127.0.0.1:\(APIEndpoints.defaultPort)")!
    }

    nonisolated static func healthOK(_ base: URL, timeout: TimeInterval = DiscoveryConfig.healthTimeout) async -> Bool {
        let healthURL = base.appendingPathComponent("health")
        var request = URLRequest(url: healthURL, timeoutInterval: timeout)
        request.httpMethod = "GET"
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            return (response as? HTTPURLResponse)?.statusCode == 200
        } catch {
            return false
        }
    }

    private func discoverBackend() async throws -> URL {
        if let manual = manualHost, !manual.isEmpty,
           let url = URL(string: "http://\(manual):\(APIEndpoints.defaultPort)"),
           await Self.healthOK(url, timeout: DiscoveryConfig.lanProbeTimeout) {
            return url
        }

        return try await withThrowingTaskGroup(of: URL?.self) { group in
            for host in APIEndpoints.discoveryHosts {
                group.addTask {
                    guard let url = URL(string: "http://\(host):\(APIEndpoints.defaultPort)") else {
                        return nil
                    }
                    return await Self.healthOK(url, timeout: DiscoveryConfig.lanProbeTimeout) ? url : nil
                }
            }

            group.addTask {
                guard let url = try? await self.discoverViaBonjour(), await Self.healthOK(url) else {
                    return nil
                }
                return url
            }

            for try await result in group {
                if let url = result {
                    group.cancelAll()
                    return url
                }
            }

            throw BackendDiscoveryError.notFound
        }
    }

    private func discoverViaBonjour() async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let resolver = BonjourResolver(continuation: continuation)
            resolver.start()
        }
    }
}

private final class BonjourResolver: NSObject, NetServiceBrowserDelegate, NetServiceDelegate {
    private let browser = NetServiceBrowser()
    private var service: NetService?
    private let continuation: CheckedContinuation<URL, Error>
    private var finished = false
    private var timeoutWork: DispatchWorkItem?
    private var resolveTimeoutWork: DispatchWorkItem?
    /// NetServiceBrowser.delegate is weak — retain self until the continuation resumes.
    private var selfRetain: BonjourResolver?

    init(continuation: CheckedContinuation<URL, Error>) {
        self.continuation = continuation
        super.init()
    }

    func start() {
        selfRetain = self
        browser.delegate = self
        browser.searchForServices(ofType: APIEndpoints.bonjourServiceType, inDomain: "local.")

        let work = DispatchWorkItem { [weak self] in
            self?.finish(.failure(BackendDiscoveryError.timeout))
        }
        timeoutWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + DiscoveryConfig.browseTimeout, execute: work)
    }

    private func finish(_ result: Result<URL, Error>) {
        guard !finished else { return }
        finished = true
        timeoutWork?.cancel()
        resolveTimeoutWork?.cancel()
        browser.stop()
        service?.stop()
        service = nil
        browser.delegate = nil

        switch result {
        case .success(let url):
            continuation.resume(returning: url)
        case .failure(let error):
            continuation.resume(throwing: error)
        }

        selfRetain = nil
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didFind found: NetService, moreComing: Bool) {
        guard service == nil else { return }
        service = found
        found.delegate = self
        found.resolve(withTimeout: DiscoveryConfig.resolveTimeout)

        let work = DispatchWorkItem { [weak self] in
            self?.finish(.failure(BackendDiscoveryError.timeout))
        }
        resolveTimeoutWork = work
        DispatchQueue.main.asyncAfter(
            deadline: .now() + DiscoveryConfig.resolveTimeout + 0.5,
            execute: work
        )
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
        finish(.failure(BackendDiscoveryError.notFound))
    }

    func netServiceBrowserDidStopSearch(_ browser: NetServiceBrowser) {
        guard !finished, service == nil else { return }
        finish(.failure(BackendDiscoveryError.notFound))
    }

    func netServiceDidResolveAddress(_ sender: NetService) {
        guard let host = sender.hostName else {
            finish(.failure(BackendDiscoveryError.notFound))
            return
        }
        let hostClean = host.hasSuffix(".") ? String(host.dropLast()) : host
        let port = sender.port
        guard port > 0, let url = URL(string: "http://\(hostClean):\(port)") else {
            finish(.failure(BackendDiscoveryError.notFound))
            return
        }
        finish(.success(url))
    }

    func netService(_ sender: NetService, didNotResolve errorDict: [String: NSNumber]) {
        finish(.failure(BackendDiscoveryError.notFound))
    }
}
