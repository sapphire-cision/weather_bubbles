import Foundation

/// The one thing a bubble says at a glance. Ordered by how much it should worry you.
public enum Sky: Int, Comparable, Sendable, CaseIterable {
    case clear, partlyCloudy, cloudy, fog, showers, rain

    public static func < (a: Sky, b: Sky) -> Bool { a.rawValue < b.rawValue }

    /// Nil when rain chance is missing (we can't rule rain out) or the sky is otherwise unknown.
    public init?(_ c: HourlyConditions) {
        guard let pop = c.precipitationProbability else { return nil }
        if pop >= 50, let mm = c.precipitationMM, mm >= 0.3 { self = .rain; return }
        if pop >= 30 { self = .showers; return }
        if let v = c.visibilityM, v < 2000 { self = .fog; return }
        guard let cc = c.cloudCover else { return nil }
        self = cc >= 80 ? .cloudy : cc >= 40 ? .partlyCloudy : .clear
    }

    public var label: String {
        switch self {
        case .clear: return "Clear"
        case .partlyCloudy: return "Partly cloudy"
        case .cloudy: return "Cloudy"
        case .fog: return "Fog"
        case .showers: return "Showers"
        case .rain: return "Rain"
        }
    }

    /// SF Symbol name. Night swaps sun for moon.
    public func symbol(isDay: Bool?) -> String {
        let night = isDay == false
        switch self {
        case .clear: return night ? "moon.stars.fill" : "sun.max.fill"
        case .partlyCloudy: return night ? "cloud.moon.fill" : "cloud.sun.fill"
        case .cloudy: return "cloud.fill"
        case .fog: return "cloud.fog.fill"
        case .showers: return "cloud.drizzle.fill"
        case .rain: return "cloud.rain.fill"
        }
    }

    /// What the route band groups by: sky detail inside "dry" doesn't change the decision.
    public var wetness: Wetness {
        switch self {
        case .clear, .partlyCloudy, .cloudy: return .dry
        case .fog: return .fog
        case .showers: return .showers
        case .rain: return .rain
        }
    }
}

public enum Wetness: Int, Comparable, Sendable, CaseIterable {
    case dry, fog, showers, rain

    public static func < (a: Wetness, b: Wetness) -> Bool { a.rawValue < b.rawValue }

    public var label: String {
        switch self {
        case .dry: return "Dry"
        case .fog: return "Fog"
        case .showers: return "Showers"
        case .rain: return "Rain"
        }
    }
}

public enum Describe {
    public static func label(_ c: HourlyConditions) -> String {
        Sky(c)?.label ?? "Unknown sky"
    }

    public static func temperature(_ celsius: Double, fahrenheit: Bool) -> String {
        fahrenheit ? "\(Int((celsius * 9 / 5 + 32).rounded()))°" : "\(Int(celsius.rounded()))°"
    }
}
