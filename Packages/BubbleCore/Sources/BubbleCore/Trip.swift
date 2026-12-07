import Foundation

public struct CurvePoint: Hashable, Sendable {
    public let departure: Date
    public let score: Double?
    /// Worst wetness along the route for this departure; nil if part has no forecast.
    public let worst: Wetness?

    public init(departure: Date, score: Double?, worst: Wetness? = nil) {
        self.departure = departure
        self.score = score
        self.worst = worst
    }
}

public struct DepartureWindow: Hashable, Sendable {
    public let start: Date
    public let end: Date
    public let best: Date
    public let score: Double

    public func contains(_ d: Date) -> Bool { (start...end).contains(d) }
}

/// A route with forecasts for each sample point. Changing the departure needs no new fetch,
/// because each point's forecast covers the next few days.
public struct Trip: Sendable {
    public let plan: Plan
    public let samples: [RouteSample]
    public let forecasts: [PointForecast]

    public init(plan: Plan, samples: [RouteSample], forecasts: [PointForecast]) {
        precondition(samples.count == forecasts.count,
                     "samples (\(samples.count)) and forecasts (\(forecasts.count)) must align")
        self.plan = plan
        self.samples = samples
        self.forecasts = forecasts
    }

    public var travelTime: TimeInterval { samples.last?.offset ?? 0 }

    public func bubbles(departingAt departure: Date) -> [Bubble] {
        zip(samples, forecasts).enumerated().map { i, pair in
            let arrival = departure.addingTimeInterval(pair.0.offset)
            let c = pair.1.conditions(at: arrival)
            return Bubble(index: i, sample: pair.0, arrival: arrival, conditions: c,
                          score: c.flatMap { Scoring.score($0, mode: plan.mode) })
        }
    }

    public func score(departingAt departure: Date) -> Double? {
        Scoring.tripScore(bubbles(departingAt: departure).map(\.score))
    }

    /// Departures (on `step` boundaries, from `now`, within `horizon`) whose every arrival falls
    /// inside the forecast range. Nil if there are none.
    public func departureRange(from now: Date, step: TimeInterval = 900,
                               horizon: TimeInterval = 36 * 3600) -> ClosedRange<Date>? {
        let ranges = forecasts.compactMap(\.range)
        guard ranges.count == forecasts.count, !ranges.isEmpty else { return nil }
        let earliest = max(now, ranges.map(\.lowerBound).max()!)
        let latest = min(now.addingTimeInterval(horizon),
                         ranges.map(\.upperBound).min()!.addingTimeInterval(-travelTime))
        let start = Date(timeIntervalSince1970: (earliest.timeIntervalSince1970 / step).rounded(.up) * step)
        guard start <= latest else { return nil }
        return start...latest
    }

    public func scoreCurve(from now: Date, step: TimeInterval = 900) -> [CurvePoint] {
        guard let range = departureRange(from: now, step: step) else { return [] }
        return stride(from: range.lowerBound.timeIntervalSince1970,
                      through: range.upperBound.timeIntervalSince1970, by: step).map {
            let d = Date(timeIntervalSince1970: $0)
            let bubbles = bubbles(departingAt: d)
            return CurvePoint(departure: d, score: Scoring.tripScore(bubbles.map(\.score)),
                              worst: Segments.worst(bubbles))
        }
    }

    /// The best departure, widened to the contiguous stretch scoring within `tolerance` of it.
    public static func bestWindow(in curve: [CurvePoint], tolerance: Double = 0.02) -> DepartureWindow? {
        guard let bestIndex = curve.indices.filter({ curve[$0].score != nil })
            .max(by: { curve[$0].score! < curve[$1].score! }) else { return nil }
        let best = curve[bestIndex].score!
        func ok(_ i: Int) -> Bool { (curve[i].score ?? -1) >= best - tolerance }
        var lo = bestIndex, hi = bestIndex
        while lo > 0 && ok(lo - 1) { lo -= 1 }
        while hi < curve.count - 1 && ok(hi + 1) { hi += 1 }
        return DepartureWindow(start: curve[lo].departure, end: curve[hi].departure,
                               best: curve[bestIndex].departure, score: best)
    }
}
