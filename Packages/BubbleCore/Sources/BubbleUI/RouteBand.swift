import BubbleCore
import SwiftUI

/// The route as one band split into dry / fog / showers / rain stretches, with a bubble at
/// each end and a one-line summary that names only the stretches that change.
public struct RouteBand: View {
    let bubbles: [Bubble]
    let fahrenheit: Bool

    public init(bubbles: [Bubble], fahrenheit: Bool) {
        self.bubbles = bubbles
        self.fahrenheit = fahrenheit
    }

    public var body: some View {
        let segments = Segments.of(bubbles)
        let total = max(1, bubbles.last?.sample.offset ?? 1)
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                endpoint(bubbles.first, time: bubbles.first?.arrival)
                GeometryReader { geo in
                    HStack(spacing: 2) {
                        ForEach(segments, id: \.firstIndex) { seg in
                            let frac = CGFloat((seg.endOffset - seg.startOffset) / total)
                            let width = max(6, geo.size.width * frac - 2)
                            RoundedRectangle(cornerRadius: 5)
                                .fill(BubbleStyle.color(for: seg.wetness))
                                .frame(width: width)
                                .overlay {
                                    if seg.wetness != .dry, width >= 22 {
                                        Image(systemName: BubbleStyle.symbol(for: seg.wetness))
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(.white)
                                    }
                                }
                        }
                    }
                }
                .frame(height: 18)
                .padding(.top, 8)
                endpoint(bubbles.last, time: bubbles.last?.arrival)
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: segments)
            if !segments.isEmpty {
                Text(Self.summary(segments))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .contentTransition(.opacity)
            }
        }
    }

    private func endpoint(_ b: Bubble?, time: Date?) -> some View {
        VStack(spacing: 2) {
            BubbleView(conditions: b?.conditions, fahrenheit: fahrenheit, diameter: 32, showsTemperature: true)
            if let time {
                Text(time.formatted(.dateTime.hour().minute()))
                    .font(.system(size: 9, weight: .medium).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .fixedSize()
            }
        }
    }

    /// "Dry the whole way", or "Dry · Showers 2:20–2:35 · Dry".
    static func summary(_ segments: [RouteSegment]) -> String {
        func name(_ w: Wetness?) -> String { w?.label ?? "No forecast" }
        if segments.count == 1 { return "\(name(segments[0].wetness)) the whole way" }
        return segments.map { seg in
            if seg.wetness == .dry { return "Dry" }
            let t = { (d: Date) in d.formatted(.dateTime.hour().minute()) }
            return "\(name(seg.wetness)) \(t(seg.startArrival))–\(t(seg.endArrival))"
        }.joined(separator: " · ")
    }
}
