import Foundation

/// Conditions at one place and time. Any field the source didn't provide is nil, never guessed.
public struct HourlyConditions: Codable, Hashable, Sendable {
    public var time: Date
    public var temperatureC: Double?
    /// 0–100.
    public var precipitationProbability: Double?
    /// mm over the preceding hour (Open-Meteo convention).
    public var precipitationMM: Double?
    /// 0–100.
    public var cloudCover: Double?
    public var visibilityM: Double?
    public var windSpeedKph: Double?
    /// Direction the wind blows FROM, degrees.
    public var windDirectionDeg: Double?
    public var isDay: Bool?

    public init(time: Date, temperatureC: Double? = nil, precipitationProbability: Double? = nil,
                precipitationMM: Double? = nil, cloudCover: Double? = nil, visibilityM: Double? = nil,
                windSpeedKph: Double? = nil, windDirectionDeg: Double? = nil, isDay: Bool? = nil) {
        self.time = time
        self.temperatureC = temperatureC
        self.precipitationProbability = precipitationProbability
        self.precipitationMM = precipitationMM
        self.cloudCover = cloudCover
        self.visibilityM = visibilityM
        self.windSpeedKph = windSpeedKph
        self.windDirectionDeg = windDirectionDeg
        self.isDay = isDay
    }
}

public struct PointForecast: Sendable {
    public let coordinate: Coordinate
    /// Sorted by time.
    public let hours: [HourlyConditions]

    public init(coordinate: Coordinate, hours: [HourlyConditions]) {
        self.coordinate = coordinate
        self.hours = hours.sorted { $0.time < $1.time }
    }

    public var range: ClosedRange<Date>? {
        guard let first = hours.first, let last = hours.last else { return nil }
        return first.time...last.time
    }

    /// Conditions at `date`, interpolated between the bracketing hours so the departure
    /// slider moves smoothly. Nil outside the forecast range.
    public func conditions(at date: Date) -> HourlyConditions? {
        guard let range, range.contains(date) else { return nil }
        guard let i = hours.lastIndex(where: { $0.time <= date }) else { return nil }
        if i == hours.count - 1 { return hours[i] }
        let a = hours[i], b = hours[i + 1]
        let span = b.time.timeIntervalSince(a.time)
        let f = span > 0 ? date.timeIntervalSince(a.time) / span : 0
        return HourlyConditions(
            time: date,
            temperatureC: lerp(a.temperatureC, b.temperatureC, f),
            precipitationProbability: lerp(a.precipitationProbability, b.precipitationProbability, f),
            precipitationMM: lerp(a.precipitationMM, b.precipitationMM, f),
            cloudCover: lerp(a.cloudCover, b.cloudCover, f),
            visibilityM: lerp(a.visibilityM, b.visibilityM, f),
            windSpeedKph: lerp(a.windSpeedKph, b.windSpeedKph, f),
            windDirectionDeg: lerpAngle(a.windDirectionDeg, b.windDirectionDeg, f),
            isDay: f < 0.5 ? a.isDay : b.isDay)
    }
}

func lerp(_ a: Double?, _ b: Double?, _ f: Double) -> Double? {
    guard let a, let b else { return nil }
    return a + (b - a) * f
}

func lerpAngle(_ a: Double?, _ b: Double?, _ f: Double) -> Double? {
    guard let a, let b else { return nil }
    var d = (b - a).truncatingRemainder(dividingBy: 360)
    if d > 180 { d -= 360 }
    if d < -180 { d += 360 }
    var r = (a + d * f).truncatingRemainder(dividingBy: 360)
    if r < 0 { r += 360 }
    return r
}
