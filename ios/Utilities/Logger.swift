import Foundation

enum Logger {
    static func info(_ message: String) {
        // TODO: Integrate enterprise logging and remote telemetry.
        print("[INFO] \(message)")
    }
}
