import Foundation

public enum TravelMode: String, Codable, Sendable, CaseIterable {
    case drive, hike
}

public struct Place: Codable, Hashable, Sendable, Identifiable {
    public var id: String { name }
    public var name: String
    public var coordinate: Coordinate

    public init(name: String, coordinate: Coordinate) {
        self.name = name
        self.coordinate = coordinate
    }
}

/// Everything two people need to share about a trip. It travels inside the MSMessage URL,
/// so there is no server.
public struct Plan: Hashable, Sendable {
    public var from: Place
    public var to: Place
    public var departure: Date
    public var mode: TravelMode

    public init(from: Place, to: Place, departure: Date, mode: TravelMode) {
        self.from = from
        self.to = to
        self.departure = departure
        self.mode = mode
    }

    /// The next quarter hour after `now`.
    public static func defaultDeparture(now: Date = Date()) -> Date {
        let step = 900.0
        return Date(timeIntervalSince1970: (now.timeIntervalSince1970 / step).rounded(.up) * step)
    }
}

public enum PlanCodecError: Error, Equatable, CustomStringConvertible {
    case missingField(String)
    case invalidValue(field: String, value: String)
    case unsupportedVersion(String)

    public var description: String {
        switch self {
        case .missingField(let f): return "Plan link is missing '\(f)'."
        case .invalidValue(let f, let v): return "Plan link has an invalid '\(f)': \(v)."
        case .unsupportedVersion(let v): return "Plan link version \(v) is not supported by this version of the app."
        }
    }
}

/// Encodes a Plan as URL query items (the payload of an MSMessage) and back.
public enum PlanCodec {
    public static let version = "1"
    static let base = "https://weatherbubbles.invalid/plan"

    public static func url(for plan: Plan) -> URL {
        var c = URLComponents(string: base)!
        func coord(_ v: Double) -> String { String(format: "%.5f", v) }
        c.queryItems = [
            .init(name: "v", value: version),
            .init(name: "m", value: plan.mode.rawValue),
            .init(name: "t", value: String(Int(plan.departure.timeIntervalSince1970))),
            .init(name: "fn", value: plan.from.name),
            .init(name: "fla", value: coord(plan.from.coordinate.latitude)),
            .init(name: "flo", value: coord(plan.from.coordinate.longitude)),
            .init(name: "tn", value: plan.to.name),
            .init(name: "tla", value: coord(plan.to.coordinate.latitude)),
            .init(name: "tlo", value: coord(plan.to.coordinate.longitude)),
        ]
        return c.url!
    }

    public static func plan(from url: URL) throws -> Plan {
        guard let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else {
            throw PlanCodecError.missingField("query")
        }
        func value(_ key: String) throws -> String {
            guard let v = items.first(where: { $0.name == key })?.value, !v.isEmpty else {
                throw PlanCodecError.missingField(key)
            }
            return v
        }
        func number(_ key: String, in range: ClosedRange<Double>) throws -> Double {
            let s = try value(key)
            guard let d = Double(s), d.isFinite, range.contains(d) else {
                throw PlanCodecError.invalidValue(field: key, value: s)
            }
            return d
        }
        func place(_ prefix: String) throws -> Place {
            Place(name: try value("\(prefix)n"),
                  coordinate: Coordinate(latitude: try number("\(prefix)la", in: -90...90),
                                         longitude: try number("\(prefix)lo", in: -180...180)))
        }

        let v = try value("v")
        guard v == version else { throw PlanCodecError.unsupportedVersion(v) }
        let modeRaw = try value("m")
        guard let mode = TravelMode(rawValue: modeRaw) else {
            throw PlanCodecError.invalidValue(field: "m", value: modeRaw)
        }
        let t = try number("t", in: 0...4_102_444_800) // up to year 2100
        return Plan(from: try place("f"), to: try place("t"),
                    departure: Date(timeIntervalSince1970: t), mode: mode)
    }
}
