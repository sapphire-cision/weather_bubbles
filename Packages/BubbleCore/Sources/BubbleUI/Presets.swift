import BubbleCore
import Foundation

public enum Presets {
    // Public endpoints for the demo (town centers and state parks); routing snaps them to the
    // nearest road or path.
    public static let navarro = Place(name: "Navarro", coordinate: .init(latitude: 39.1518, longitude: -123.5420))
    public static let vanDamme = Place(name: "Van Damme State Park", coordinate: .init(latitude: 39.2747, longitude: -123.7880))
    public static let navarroRedwoods = Place(name: "Navarro River Redwoods", coordinate: .init(latitude: 39.1590, longitude: -123.6466))
    public static let hendyWoods = Place(name: "Hendy Woods", coordinate: .init(latitude: 39.0748, longitude: -123.4675))
    public static let boonville = Place(name: "Boonville", coordinate: .init(latitude: 39.0124, longitude: -123.3721))
    public static let mendocino = Place(name: "Mendocino Headlands", coordinate: .init(latitude: 39.3076, longitude: -123.7995))

    public static let all = [navarro, vanDamme, navarroRedwoods, hendyWoods, boonville, mendocino]

    public static func defaultPlan(now: Date = Date()) -> Plan {
        Plan(from: navarro, to: mendocino, departure: Plan.defaultDeparture(now: now), mode: .drive)
    }
}
