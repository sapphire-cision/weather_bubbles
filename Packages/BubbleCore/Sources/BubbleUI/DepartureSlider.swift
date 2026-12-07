import BubbleCore
import SwiftUI

/// Departure picker: your time and the best time side by side, then a strip of how good
/// every departure is (best window outlined, your pick marked) with a slider.
public struct DepartureSlider: View {
    let curve: [CurvePoint]
    let window: DepartureWindow?
    let verdict: (Date) -> String
    let compact: Bool
    @Binding var departure: Date

    public init(curve: [CurvePoint], window: DepartureWindow?, verdict: @escaping (Date) -> String,
                compact: Bool = false, departure: Binding<Date>) {
        self.curve = curve
        self.window = window
        self.verdict = verdict
        self.compact = compact
        self._departure = departure
    }

    private var index: Int {
        curve.indices.min { abs(curve[$0].departure.timeIntervalSince(departure)) < abs(curve[$1].departure.timeIntervalSince(departure)) } ?? 0
    }

    private var inWindow: Bool { window?.contains(departure) ?? false }

    /// The first slider stop is "now" (rounded up to the quarter hour).
    private var isNow: Bool { curve.first?.departure == departure }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !compact { Text("When are you leaving?").font(.subheadline.weight(.semibold)) }

            // Your pick and the recommendation side by side, so it's obvious which is set
            // and what the app suggests instead.
            HStack(alignment: .top, spacing: 10) {
                timeCard(title: isNow ? "Your time · now" : "Your time", date: departure,
                         isBest: inWindow, footer: inWindow ? "✓ In the best window" : nil)
                if let w = window, !inWindow {
                    Button {
                        withAnimation(.spring) { departure = w.best }
                    } label: {
                        timeCard(title: "Best time", date: w.best, isBest: true, footer: "Tap to switch")
                    }
                    .buttonStyle(.plain)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }

            if curve.count > 1 {
                strip
                Slider(value: Binding(
                    get: { Double(index) },
                    set: { departure = curve[min(curve.count - 1, max(0, Int($0.rounded())))].departure }
                ), in: 0...Double(curve.count - 1), step: 1)
                .sensoryFeedback(.selection, trigger: index)
                .sensoryFeedback(.success, trigger: inWindow) { _, entered in entered }
                .padding(.top, -6)
                if !compact {
                    Text("Drag to try other times. Bar color = wettest stretch, outline = best window.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
        .animation(.spring(response: 0.3), value: inWindow)
    }

    private func timeCard(title: String, date: Date, isBest: Bool, footer: String?) -> some View {
        let worst = curve.min { abs($0.departure.timeIntervalSince(date)) < abs($1.departure.timeIntervalSince(date)) }?.worst
        return VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased()).font(.caption2.weight(.bold)).foregroundStyle(.secondary)
            Text(When.label(date))
                .font(.headline.monospacedDigit())
                .contentTransition(.numericText())
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Circle().fill(BubbleStyle.color(for: worst)).frame(width: 7, height: 7)
                Text(verdict(date)).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let footer {
                Text(footer).font(.caption.weight(.semibold)).foregroundStyle(.green)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12)
            .fill(isBest ? Color.green.opacity(0.12) : Color.secondary.opacity(0.10)))
        .overlay(RoundedRectangle(cornerRadius: 12)
            .strokeBorder(isBest ? Color.green.opacity(0.6) : Color.clear, lineWidth: 1.5))
    }

    /// Score bars, the best window outlined, a marker at your pick, and day names at midnight.
    private var strip: some View {
        GeometryReader { geo in
            let n = CGFloat(curve.count)
            let w = geo.size.width / n
            ZStack(alignment: .topLeading) {
                Canvas { ctx, size in
                    for (i, p) in curve.enumerated() {
                        let h = 22 * CGFloat(0.25 + 0.75 * (p.score ?? 0))
                        let rect = CGRect(x: CGFloat(i) * w, y: 22 - h, width: max(1, w - 0.5), height: h)
                        ctx.fill(Path(rect), with: .color(BubbleStyle.color(for: p.worst).opacity(0.85)))
                    }
                }
                .frame(height: 22)
                if let win = window,
                   let lo = curve.firstIndex(where: { $0.departure == win.start }),
                   let hi = curve.firstIndex(where: { $0.departure == win.end }) {
                    RoundedRectangle(cornerRadius: 4)
                        .strokeBorder(.green, lineWidth: 2)
                        .frame(width: max(6, CGFloat(hi - lo + 1) * w), height: 28)
                        .offset(x: CGFloat(lo) * w, y: -3)
                }
                Capsule()
                    .fill(.primary)
                    .frame(width: 2, height: 30)
                    .offset(x: (CGFloat(index) + 0.5) * w - 1, y: -4)
                ForEach(dayStarts, id: \.self) { i in
                    Text(When.day(curve[i].departure, short: true))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize()
                        // Keep the label inside the strip near the right edge.
                        .offset(x: min(CGFloat(i) * w, geo.size.width - 56), y: 28)
                    Rectangle().fill(.secondary.opacity(0.5)).frame(width: 1, height: 22)
                        .offset(x: CGFloat(i) * w)
                }
            }
        }
        .frame(height: 42)
    }

    /// Index 0 plus every departure at local midnight.
    private var dayStarts: [Int] {
        let cal = Calendar.current
        return curve.indices.filter { i in
            i == 0 || cal.component(.hour, from: curve[i].departure) == 0 && cal.component(.minute, from: curve[i].departure) == 0
        }
    }
}

/// Human day words. "Today"/"Tomorrow" beat "Mon"/"Tue" when you're deciding right now.
public enum When {
    public static func day(_ d: Date, short: Bool = false, now: Date = Date(),
                           calendar cal: Calendar = .current) -> String {
        if cal.isDate(d, inSameDayAs: now) { return "Today" }
        if let t = cal.date(byAdding: .day, value: 1, to: now), cal.isDate(d, inSameDayAs: t) { return "Tomorrow" }
        return d.formatted(.dateTime.weekday(short ? .abbreviated : .wide))
    }

    public static func label(_ d: Date) -> String {
        "\(day(d)) \(d.formatted(.dateTime.hour().minute()))"
    }

    public static func range(_ w: DepartureWindow) -> String {
        Calendar.current.isDate(w.start, inSameDayAs: w.end)
            ? "\(label(w.start))–\(w.end.formatted(.dateTime.hour().minute()))"
            : "\(label(w.start)) – \(label(w.end))"
    }
}
