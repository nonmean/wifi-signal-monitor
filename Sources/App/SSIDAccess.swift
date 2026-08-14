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
        // A later sample picks up the SSID now that access is granted.
    }
}
