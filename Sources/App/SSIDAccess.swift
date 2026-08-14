import CoreLocation
import Foundation

/// On modern macOS the SSID is only returned to apps that hold Location
/// permission. This helper requests it lazily, when the user opts in.
final class SSIDAccess: NSObject, CLLocationManagerDelegate {
    static let shared = SSIDAccess()
    private var manager: CLLocationManager?

    func requestIfNeeded() {
        guard CLLocationManager.locationServicesEnabled() else { return }
        let m = CLLocationManager()
        m.delegate = self
        manager = m
        switch m.authorizationStatus {
        case .notDetermined:
            m.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            break
        default:
            break
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        // The SSID becomes readable now; re-sample immediately.
        NotificationCenter.default.post(name: .refreshRequested, object: nil)
    }
}
