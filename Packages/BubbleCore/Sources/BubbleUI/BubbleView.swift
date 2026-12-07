import BubbleCore
import SwiftUI

/// One weather bubble, built around the decision (is it wet?):
/// a big sky symbol, a water level that rises with rain chance, a rim tinted by wetness,
/// a temperature tag only when asked, and a wind badge only when wind is strong.
/// A dashed outline means no forecast for that time.
public struct BubbleView: View {
    let conditions: HourlyConditions?
    let fahrenheit: Bool
    let diameter: CGFloat
    let showsTemperature: Bool

    public init(conditions: HourlyConditions?, fahrenheit: Bool, diameter: CGFloat = 36,
                showsTemperature: Bool = false) {
        self.conditions = conditions
        self.fahrenheit = fahrenheit
        self.diameter = diameter
        self.showsTemperature = showsTemperature
    }

    public var body: some View {
        VStack(spacing: 2) {
            sphere
            if showsTemperature, let t = conditions?.temperatureC {
                Text(Describe.temperature(t, fahrenheit: fahrenheit))
                    .font(.system(size: max(10, diameter * 0.32), weight: .semibold, design: .rounded))
                    .padding(.horizontal, 4)
                    .background(Capsule().fill(.background.opacity(0.85)))
            }
        }
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private var sphere: some View {
        if let c = conditions, let sky = Sky(c) {
            let pop = min(1, max(0, (c.precipitationProbability ?? 0) / 100))
            let rim = BubbleStyle.color(for: sky.wetness)
            ZStack {
                Circle().fill(.background)
                // Water level: rises with rain chance, like a glass filling.
                Rectangle()
                    .fill(LinearGradient(colors: [BubbleStyle.water.opacity(0.35), BubbleStyle.water.opacity(0.6)],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(height: diameter * pop)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .animation(.spring(response: 0.4, dampingFraction: 0.85), value: pop)
                Image(systemName: sky.symbol(isDay: c.isDay))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(BubbleStyle.symbolColors(sky, isDay: c.isDay).0,
                                     BubbleStyle.symbolColors(sky, isDay: c.isDay).1)
                    .font(.system(size: diameter * 0.46))
                    .contentTransition(.symbolEffect(.replace))
                // Gloss so it still reads as a bubble.
                Ellipse()
                    .fill(.white.opacity(0.5))
                    .frame(width: diameter * 0.24, height: diameter * 0.13)
                    .rotationEffect(.degrees(-30))
                    .offset(x: -diameter * 0.2, y: -diameter * 0.26)
            }
            .frame(width: diameter, height: diameter)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(rim, lineWidth: sky.wetness == .dry ? 1.5 : 2.5))
            .overlay(alignment: .topTrailing) { windBadge(c) }
        } else {
            Circle()
                .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                .foregroundStyle(.secondary)
                .background(Circle().fill(.background.opacity(0.7)))
                .overlay(Text("?").font(.system(size: diameter * 0.4, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary))
                .frame(width: diameter, height: diameter)
        }
    }

    /// Only strong wind earns a mark (25 km/h, about 15 mph).
    @ViewBuilder
    private func windBadge(_ c: HourlyConditions) -> some View {
        if let w = c.windSpeedKph, w >= 25 {
            Image(systemName: "wind")
                .font(.system(size: diameter * 0.26, weight: .bold))
                .foregroundStyle(.white)
                .padding(3)
                .background(Circle().fill(.teal))
                .offset(x: 4, y: -4)
        }
    }

    private var accessibilityText: Text {
        guard let c = conditions else { return Text("No forecast for this time") }
        var parts = [Describe.label(c)]
        if let t = c.temperatureC { parts.append(Describe.temperature(t, fahrenheit: fahrenheit)) }
        if let p = c.precipitationProbability { parts.append("\(Int(p))% chance of rain") }
        if let w = c.windSpeedKph, w >= 25 { parts.append("windy") }
        return Text(parts.joined(separator: ", "))
    }
}

public enum BubbleStyle {
    static let water = Color(red: 0.25, green: 0.55, blue: 0.95)
    static let cloud = Color(red: 0.55, green: 0.60, blue: 0.68)
    static let sun = Color(red: 1.0, green: 0.76, blue: 0.10)
    static let moon = Color(red: 0.55, green: 0.55, blue: 0.85)

    /// Palette layers per symbol (cloud first, then sun/moon/drops). Multicolor clouds are
    /// white, which vanishes on a light bubble.
    static func symbolColors(_ sky: Sky, isDay: Bool?) -> (Color, Color) {
        let light = isDay == false ? moon : sun
        switch sky {
        case .clear: return (light, light)
        case .partlyCloudy: return (cloud, light)
        case .cloudy, .fog: return (cloud, cloud)
        case .showers, .rain: return (cloud, water)
        }
    }

    /// One color per wetness, used by bubble rims, the route band, the departure strip, and dots.
    /// Green means "good", so only dry gets it.
    public static func color(for wetness: Wetness?) -> Color {
        switch wetness {
        case .dry: return Color(red: 0.36, green: 0.75, blue: 0.42)
        case .fog: return Color(red: 0.58, green: 0.62, blue: 0.70)
        case .showers: return Color(red: 0.95, green: 0.68, blue: 0.20)
        case .rain: return Color(red: 0.90, green: 0.33, blue: 0.30)
        case nil: return .gray.opacity(0.35)
        }
    }

    public static func symbol(for wetness: Wetness?) -> String {
        switch wetness {
        case .dry: return "sun.max.fill"
        case .fog: return "cloud.fog.fill"
        case .showers: return "cloud.drizzle.fill"
        case .rain: return "cloud.rain.fill"
        case nil: return "questionmark.circle"
        }
    }
}
