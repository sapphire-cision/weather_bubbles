import Foundation

/// A stretch of the route with the same wetness. `wetness` nil means no forecast there.
public struct RouteSegment: Hashable, Sendable {
    public let wetness: Wetness?
    public let firstIndex: Int
    public let lastIndex: Int
    public let startOffset: TimeInterval
    public let endOffset: TimeInterval
    public let startArrival: Date
    public let endArrival: Date
}

public enum Segments {
    /// Group consecutive bubbles by wetness. Each segment runs until the next one starts,
    /// so the band has no gaps.
    public static func of(_ bubbles: [Bubble]) -> [RouteSegment] {
        guard !bubbles.isEmpty else { return [] }
        func kind(_ b: Bubble) -> Wetness? { b.conditions.flatMap(Sky.init)?.wetness }
        var starts = [0]
        for i in 1..<bubbles.count where kind(bubbles[i]) != kind(bubbles[i - 1]) { starts.append(i) }
        return starts.enumerated().map { n, first in
            let last = n + 1 < starts.count ? starts[n + 1] - 1 : bubbles.count - 1
            let endBubble = n + 1 < starts.count ? bubbles[starts[n + 1]] : bubbles[last]
            return RouteSegment(wetness: kind(bubbles[first]), firstIndex: first, lastIndex: last,
                                startOffset: bubbles[first].sample.offset, endOffset: endBubble.sample.offset,
                                startArrival: bubbles[first].arrival, endArrival: endBubble.arrival)
        }
    }

    /// The worst wetness along the route, or nil if any stretch has no forecast.
    public static func worst(_ bubbles: [Bubble]) -> Wetness? {
        let kinds = bubbles.map { $0.conditions.flatMap(Sky.init)?.wetness }
        guard !kinds.isEmpty, !kinds.contains(where: { $0 == nil }) else { return nil }
        return kinds.compactMap { $0 }.max()
    }

    /// Which bubbles get a temperature label: the ends, plus anywhere it has moved at least
    /// `threshold` °C since the last label. Everything else stays quiet.
    public static func temperatureLabelIndices(_ bubbles: [Bubble], threshold: Double = 1.7) -> Set<Int> {
        var out = Set<Int>()
        var lastShown: Double?
        for (i, b) in bubbles.enumerated() {
            guard let t = b.conditions?.temperatureC else { continue }
            if lastShown == nil || abs(t - lastShown!) >= threshold {
                out.insert(i)
                lastShown = t
            }
        }
        if let last = bubbles.indices.last, bubbles[last].conditions?.temperatureC != nil { out.insert(last) }
        return out
    }
}
