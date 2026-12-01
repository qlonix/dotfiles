import Foundation
import CoreLocation

// Prints the current location as "latitude,longitude" and exits 0.
// Exits 1 when no location could be obtained (denied, timed out, ...).
// Build with scripts/build_get_location.sh (embeds the Info.plist that
// Location Services requires for command-line tools).

final class Locator: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private(set) var result: String?
    private(set) var finished = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func run(timeout: TimeInterval) {
        manager.requestWhenInUseAuthorization()
        manager.requestLocation()
        let deadline = Date().addingTimeInterval(timeout)
        while !finished && Date() < deadline {
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.5))
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            finished = true
        default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let loc = locations.last, loc.horizontalAccuracy >= 0 {
            result = "\(loc.coordinate.latitude),\(loc.coordinate.longitude)"
        }
        finished = true
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if (error as? CLError)?.code == .locationUnknown {
            // Transient: macOS often reports this while still fixing a
            // position. Retry until run()'s deadline gives up.
            manager.requestLocation()
        } else {
            finished = true
        }
    }
}

let locator = Locator()
locator.run(timeout: 12)
if let result = locator.result {
    print(result)
    exit(0)
}
exit(1)
