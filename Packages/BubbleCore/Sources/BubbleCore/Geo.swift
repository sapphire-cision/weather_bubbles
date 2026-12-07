import Foundation

public struct Coordinate: Codable, Hashable, Sendable {
    public let latitude: Double
    public let longitude: Double

    public init(latitude: Double, longitude: Double) {
        precondition((-90...90).contains(latitude), "latitude out of range: \(latitude)")
        precondition((-180...180).contains(longitude), "longitude out of range: \(longitude)")
        self.latitude = latitude
        self.longitude = longitude
    }

    /// Great-circle distance in meters (haversine).
    public func distance(to other: Coordinate) -> Double {
        let r = 6_371_000.0
        let phi1 = latitude * .pi / 180
        let phi2 = other.latitude * .pi / 180
        let dPhi = phi2 - phi1
        let dLambda = (other.longitude - longitude) * .pi / 180
        let a = sin(dPhi / 2) * sin(dPhi / 2) + cos(phi1) * cos(phi2) * sin(dLambda / 2) * sin(dLambda / 2)
        return 2 * r * atan2(sqrt(a), sqrt(1 - a))
    }

    /// Straight-line interpolation. Fine for the short segments of a route polyline.
    public func interpolated(to other: Coordinate, fraction f: Double) -> Coordinate {
        Coordinate(latitude: latitude + (other.latitude - latitude) * f,
                   longitude: longitude + (other.longitude - longitude) * f)
    }
}
