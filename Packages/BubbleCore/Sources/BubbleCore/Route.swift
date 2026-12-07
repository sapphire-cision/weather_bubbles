import Foundation

public enum RouteError: Error, Equatable, CustomStringConvertible {
    case tooFewPoints(Int)
    case nonPositiveTravelTime(TimeInterval)
    case nonPositiveInterval(TimeInterval)
    case zeroLength
    case noRoute

    public var description: String {
        switch self {
        case .tooFewPoints(let n): return "Route needs at least 2 points, got \(n)."
        case .nonPositiveTravelTime(let t): return "Route travel time must be positive, got \(t)s."
        case .nonPositiveInterval(let t): return "Sampling interval must be positive, got \(t)s."
        case .zeroLength: return "Route has zero length."
        case .noRoute: return "No route found between these places."
        }
    }
}

/// A point on the route plus how long after departure you reach it.
public struct RouteSample: Hashable, Sendable {
    public let coordinate: Coordinate
    /// Seconds after departure.
    public let offset: TimeInterval
    /// Meters from the start along the route.
    public let distance: Double
}

public enum RouteSampler {
    /// Pick a sampling interval that gives roughly `targetCount` bubbles, in 5-minute steps.
    public static func interval(forTravelTime t: TimeInterval, targetCount: Int = 8) -> TimeInterval {
        let step = 300.0
        return max(step, (t / Double(max(1, targetCount)) / step).rounded() * step)
    }

    /// Sample the route every `interval` seconds of travel, plus the destination.
    /// Assumes constant speed along the polyline: the router gives only a total time.
    public static func sample(points: [Coordinate], travelTime: TimeInterval,
                              interval: TimeInterval) throws -> [RouteSample] {
        guard points.count >= 2 else { throw RouteError.tooFewPoints(points.count) }
        guard travelTime > 0 else { throw RouteError.nonPositiveTravelTime(travelTime) }
        guard interval > 0 else { throw RouteError.nonPositiveInterval(interval) }

        var cumulative = [0.0]
        for i in 1..<points.count {
            cumulative.append(cumulative[i - 1] + points[i - 1].distance(to: points[i]))
        }
        let total = cumulative.last!
        guard total > 0 else { throw RouteError.zeroLength }

        var offsets = Array(stride(from: 0, to: travelTime, by: interval))
        // Avoid a near-duplicate bubble right before the destination.
        if let last = offsets.last, offsets.count > 1, travelTime - last < interval * 0.6 {
            offsets.removeLast()
        }
        offsets.append(travelTime)

        var segment = 0
        return offsets.map { offset in
            let d = total * offset / travelTime
            while segment < points.count - 2 && cumulative[segment + 1] < d { segment += 1 }
            let segLen = cumulative[segment + 1] - cumulative[segment]
            let f = segLen > 0 ? (d - cumulative[segment]) / segLen : 0
            let c = points[segment].interpolated(to: points[segment + 1], fraction: min(1, max(0, f)))
            return RouteSample(coordinate: c, offset: offset, distance: d)
        }
    }
}
