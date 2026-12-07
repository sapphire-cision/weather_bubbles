import Foundation

public struct Bubble: Identifiable, Hashable, Sendable {
    public var id: Int { index }
    public let index: Int
    public let sample: RouteSample
    public let arrival: Date
    /// Nil when the arrival is outside the forecast range.
    public let conditions: HourlyConditions?
    public let score: Double?
}
