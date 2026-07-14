import Foundation

enum DiscoveryConfig {
    static let browseTimeout: TimeInterval = 4
    static let resolveTimeout: TimeInterval = 2
    static let healthTimeout: TimeInterval = 3
    static let lanProbeTimeout: TimeInterval = 3
    static let staleHostTimeout: TimeInterval = 1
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
            return "Could not find the Geonexis backend. Use the same Wi‑Fi/hotspot as your Mac (\(APIEndpoints.lanHost)) and ensure the backend is running."
        case .timeout:
            return "Timed out searching for the backend. Check Wi‑Fi/hotspot and try again."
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
        if forceRefresh {
            clearStoredCache()
        } else if let cached = await validatedCachedURL() {
            return cached
        } else {
            clearStoredCache()
        }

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

    /// Returns a cached URL only after a live `/health` check (avoids stale hotspot IPs).
    private func validatedCachedURL() async -> URL? {
        for candidate in [cachedBaseURL, storedURL()].compactMap({ $0 }) {
            guard shouldProbeHost(candidate.host) else {
                clearStoredCache()
                continue
            }
            let timeout = probeTimeout(for: candidate.host)
            if await Self.healthOK(candidate, timeout: timeout) {
                remember(candidate)
                return candidate
            }
            clearStoredCache()
        }
        return nil
    }

    /// Skip cached IPs from a previous Wi‑Fi/hotspot without waiting on a dead host.
    private func shouldProbeHost(_ host: String?) -> Bool {
        guard let host, !host.isEmpty else { return false }
        if let manual = manualHost, !manual.isEmpty {
            return host == manual
        }
        if host == APIEndpoints.lanHost {
            return true
        }
        return APIEndpoints.fallbackHosts.contains(host)
    }

    private func probeTimeout(for host: String?) -> TimeInterval {
        guard let host else { return DiscoveryConfig.healthTimeout }
        if host == APIEndpoints.lanHost {
            return DiscoveryConfig.healthTimeout
        }
        return DiscoveryConfig.staleHostTimeout
    }

    private func storedURL() -> URL? {
        UserDefaults.standard.string(forKey: DiscoveryConfig.cacheKey).flatMap(URL.init(string:))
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

        let primary = APIEndpoints.lanHost.trimmingCharacters(in: .whitespacesAndNewlines)
        if !primary.isEmpty,
           let primaryURL = URL(string: "http://\(primary):\(APIEndpoints.defaultPort)"),
           await Self.healthOK(primaryURL, timeout: DiscoveryConfig.lanProbeTimeout) {
            return primaryURL
        }

        let secondaryHosts = APIEndpoints.discoveryHosts.filter { $0 != primary }

        return try await withThrowingTaskGroup(of: URL?.self) { group in
            for host in secondaryHosts {
                group.addTask {
                    guard let url = URL(string: "http://\(host):\(APIEndpoints.defaultPort)") else {
                        return nil
                    }
                    let timeout = host == primary
                        ? DiscoveryConfig.lanProbeTimeout
                        : DiscoveryConfig.staleHostTimeout
                    return await Self.healthOK(url, timeout: timeout) ? url : nil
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
