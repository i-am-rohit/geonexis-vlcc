import CoreLocation
import Foundation

/// Forwards `CLLocationManagerDelegate` callbacks without MainActor isolation (Swift 6 safe).
private final class LocationManagerDelegateBridge: NSObject, CLLocationManagerDelegate {
    var onAuthorizationChange: ((CLLocationManager) -> Void)?
    var onLocation: ((CLLocation) -> Void)?

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        onAuthorizationChange?(manager)
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        onLocation?(location)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Best-effort background tracking.
    }
}

@MainActor
final class WorkSessionLocationTracker: ObservableObject {
    static let trackIntervalSeconds: TimeInterval = 1800

    private let manager = CLLocationManager()
    private let delegateBridge = LocationManagerDelegateBridge()
    private var onLocation: ((CLLocation) -> Void)?
    private var timer: Timer?
    private var isTracking = false

    init() {
        manager.delegate = delegateBridge
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 50
        manager.pausesLocationUpdatesAutomatically = false
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = true

        delegateBridge.onAuthorizationChange = { [weak self] manager in
            Task { @MainActor [weak self] in
                guard let self, self.isTracking, manager.authorizationStatus == .authorizedWhenInUse else { return }
                manager.requestAlwaysAuthorization()
            }
        }
        delegateBridge.onLocation = { [weak self] location in
            Task { @MainActor [weak self] in
                guard let self, self.isTracking else { return }
                self.lastKnownLocation = location
                self.onLocation?(location)
            }
        }
    }

    private(set) var lastKnownLocation: CLLocation?

    func start(onLocation: @escaping (CLLocation) -> Void) {
        guard !isTracking else { return }
        self.onLocation = onLocation
        isTracking = true

        let status = manager.authorizationStatus
        if status == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else if status == .authorizedWhenInUse {
            manager.requestAlwaysAuthorization()
        }

        manager.startUpdatingLocation()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: Self.trackIntervalSeconds, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.manager.requestLocation()
            }
        }
        manager.requestLocation()
    }

    func stop() {
        isTracking = false
        timer?.invalidate()
        timer = nil
        manager.stopUpdatingLocation()
        onLocation = nil
    }

    func consumeLastKnownLocation(maxAge seconds: TimeInterval = 900) -> CLLocation? {
        guard let lastKnownLocation else { return nil }
        guard abs(lastKnownLocation.timestamp.timeIntervalSinceNow) <= seconds else { return nil }
        return lastKnownLocation
    }
}
