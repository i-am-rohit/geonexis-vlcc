import Foundation

/// Bonjour service published by the FastAPI backend on the local network.
enum APIEndpoints {
    static let bonjourServiceType = "_geonexis._tcp."
    static let defaultPort = 8000

    /// Primary Mac LAN IP — updated by `scripts/sync-api-config.sh`.
    static let lanHost = "172.20.10.12"

    /// Extra fallbacks when Bonjour is slow or blocked / Mac changed networks.
    static let fallbackHosts = [
        "172.20.10.12",
    ]

    /// Hosts probed in parallel during discovery (LAN first, then fallbacks).
    static var discoveryHosts: [String] {
        var hosts: [String] = []
        let primary = lanHost.trimmingCharacters(in: .whitespacesAndNewlines)
        if !primary.isEmpty {
            hosts.append(primary)
        }
        for host in fallbackHosts where !hosts.contains(host) {
            hosts.append(host)
        }
        return hosts
    }
}
