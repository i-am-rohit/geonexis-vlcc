import Foundation

/// Bonjour service published by the FastAPI backend on the local network.
enum APIEndpoints {
    static let bonjourServiceType = "_geonexis._tcp."
    static let defaultPort = 8000

    /// LAN fallbacks when Bonjour is slow or blocked. Updated by `scripts/sync-api-config.sh`.
    static let fallbackHosts = [
        "192.168.1.11",
        "172.20.10.12",
    ]
}
