import CoreLocation
import Foundation

/// Reports a single, coarse location to the backend so Discover can show
/// real distances. Foreground-only: no continuous or background tracking,
/// and coordinates are rounded to roughly 100 metres before they leave
/// the device, so the exact location is never uploaded.
@MainActor
final class LocationManager: NSObject, CLLocationManagerDelegate {
    static let shared = LocationManager()

    private let manager = CLLocationManager()
    private var inFlightReport: Task<Bool, Never>?
    private var hasRequestedAuthorization = false
    private var hasAttemptedLocation = false
    private var hasReportedLocation = false
    /// Rounded coordinate kept only in memory so a failed upload can be
    /// retried on the next Discover load without locating again.
    private var pendingCoordinate: (latitude: Double, longitude: Double)?
    private var authorizationContinuation: CheckedContinuation<CLAuthorizationStatus, Never>?
    private var locationContinuation: CheckedContinuation<CLLocation?, Never>?
    private var locationTimeoutTask: Task<Void, Never>?

    private override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func reset() {
        inFlightReport?.cancel()
        inFlightReport = nil
        hasReportedLocation = false
        hasAttemptedLocation = false
        hasRequestedAuthorization = false
        pendingCoordinate = nil
        authorizationContinuation?.resume(returning: .denied)
        authorizationContinuation = nil
        finishLocationRequest(with: nil)
    }

    /// Requests when-in-use authorization (at most once per app session)
    /// if needed, takes one location fix, and uploads it. Returns true
    /// only when a new location was uploaded successfully. Denial,
    /// restriction, location failure, and upload failure all degrade
    /// silently to false; missing distances stay unknown.
    /// Concurrent callers share one in-flight report.
    func reportLocationIfNeeded() async -> Bool {
        if hasReportedLocation { return false }
        if let inFlightReport { return await inFlightReport.value }
        let task = Task { await self.performReport() }
        inFlightReport = task
        let reported = await task.value
        if !task.isCancelled { inFlightReport = nil }
        return reported
    }

    private func performReport() async -> Bool {
        if pendingCoordinate == nil {
            guard await ensureAuthorized(), !Task.isCancelled, !hasAttemptedLocation else { return false }
            hasAttemptedLocation = true
            guard let location = await requestSingleLocation(), !Task.isCancelled else { return false }
            pendingCoordinate = (
                latitude: Self.rounded(location.coordinate.latitude),
                longitude: Self.rounded(location.coordinate.longitude)
            )
        }
        guard let pendingCoordinate else { return false }
        do {
            try await APIClient.shared.updateLocation(
                latitude: pendingCoordinate.latitude,
                longitude: pendingCoordinate.longitude
            )
        } catch {
            // Silent: the same rounded coordinate is retried on the
            // next Discover load; the user is never interrupted.
            return false
        }
        guard !Task.isCancelled else { return false }
        hasReportedLocation = true
        self.pendingCoordinate = nil
        return true
    }

    private func ensureAuthorized() async -> Bool {
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            return true
        case .notDetermined:
            guard !hasRequestedAuthorization else { return false }
            hasRequestedAuthorization = true
            let status = await withCheckedContinuation { continuation in
                self.authorizationContinuation = continuation
                self.manager.requestWhenInUseAuthorization()
            }
            return status == .authorizedWhenInUse || status == .authorizedAlways
        case .denied, .restricted:
            return false
        @unknown default:
            return false
        }
    }

    private func requestSingleLocation() async -> CLLocation? {
        await withCheckedContinuation { continuation in
            self.locationContinuation = continuation
            // Never block Discover indefinitely waiting for a fix.
            self.locationTimeoutTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(8))
                guard !Task.isCancelled else { return }
                self?.finishLocationRequest(with: nil)
            }
            self.manager.requestLocation()
        }
    }

    private func finishLocationRequest(with location: CLLocation?) {
        locationTimeoutTask?.cancel()
        locationTimeoutTask = nil
        locationContinuation?.resume(returning: location)
        locationContinuation = nil
    }

    /// Three decimal places is roughly 100 metres: enough for a
    /// distance in miles, not enough to pinpoint the user.
    private static func rounded(_ value: Double) -> Double {
        (value * 1_000).rounded() / 1_000
    }

    // MARK: - CLLocationManagerDelegate

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            // Ignore the initial notDetermined callback; only the
            // user's actual choice resolves the pending request.
            guard status != .notDetermined,
                  let continuation = self.authorizationContinuation else { return }
            self.authorizationContinuation = nil
            continuation.resume(returning: status)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let location = locations.last
        Task { @MainActor in self.finishLocationRequest(with: location) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.finishLocationRequest(with: nil) }
    }
}
