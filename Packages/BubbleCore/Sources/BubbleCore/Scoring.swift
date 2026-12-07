import Foundation

/// How pleasant conditions are, 0 (miserable) to 1 (ideal). The weights are a first guess
/// to tune by feel in the prototype.
public enum Scoring {
    /// Nil when temperature or rain chance is missing: we don't score what we can't see.
    /// Other missing fields drop out and the remaining weights are renormalized.
    public static func score(_ c: HourlyConditions, mode: TravelMode) -> Double? {
        guard let temp = c.temperatureC, let pop = c.precipitationProbability else { return nil }
        var parts: [(weight: Double, penalty: Double)] = []
        let p = clamp(pop / 100)
        // Rain is the decision, so it dominates: a 40% chance already costs a lot.
        parts.append((0.6, max(p, c.precipitationMM.map { clamp($0 / 2) } ?? 0)))
        parts.append((0.1, clamp(abs(temp - 16) / 15)))
        if let v = c.visibilityM { parts.append((0.15, clamp((10_000 - v) / 10_000))) }
        if let w = c.windSpeedKph {
            let (start, span) = mode == .hike ? (15.0, 30.0) : (30.0, 40.0)
            parts.append((0.1, clamp((w - start) / span)))
        }
        if let day = c.isDay { parts.append((0.1, day ? 0 : (mode == .hike ? 1 : 0.3))) }
        let totalWeight = parts.reduce(0) { $0 + $1.weight }
        return 1 - parts.reduce(0) { $0 + $1.weight * $1.penalty } / totalWeight
    }

    /// A trip is only as good as its worst stretch, so weight the minimum heavily.
    /// Nil if any bubble is unscored.
    public static func tripScore(_ scores: [Double?]) -> Double? {
        guard !scores.isEmpty else { return nil }
        let v = scores.compactMap { $0 }
        guard v.count == scores.count else { return nil }
        return 0.6 * v.min()! + 0.4 * v.reduce(0, +) / Double(v.count)
    }
}

func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
