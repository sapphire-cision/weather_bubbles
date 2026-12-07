import XCTest
@testable import BubbleCore

final class PlanCodecTests: XCTestCase {
    let plan = Plan(from: Place(name: "Navarro", coordinate: .init(latitude: 39.1518, longitude: -123.5420)),
                    to: Place(name: "Mendocino & Headlands", coordinate: .init(latitude: 39.3076, longitude: -123.7995)),
                    departure: Date(timeIntervalSince1970: 1_796_000_400), mode: .hike)

    func testRoundTrip() throws {
        XCTAssertEqual(try PlanCodec.plan(from: PlanCodec.url(for: plan)), plan)
    }

    func testMissingAndInvalidFieldsThrow() {
        XCTAssertThrowsError(try PlanCodec.plan(from: URL(string: "https://x.invalid/plan?v=1")!)) {
            XCTAssertEqual($0 as? PlanCodecError, .missingField("m"))
        }
        var c = URLComponents(url: PlanCodec.url(for: plan), resolvingAgainstBaseURL: false)!
        c.queryItems = c.queryItems!.map { $0.name == "fla" ? .init(name: "fla", value: "95") : $0 }
        XCTAssertThrowsError(try PlanCodec.plan(from: c.url!)) {
            XCTAssertEqual($0 as? PlanCodecError, .invalidValue(field: "fla", value: "95"))
        }
        c.queryItems = c.queryItems!.map { $0.name == "v" ? .init(name: "v", value: "9") : $0 }
        XCTAssertThrowsError(try PlanCodec.plan(from: c.url!)) {
            XCTAssertEqual($0 as? PlanCodecError, .unsupportedVersion("9"))
        }
    }

    func testDefaultDepartureRoundsUpToQuarterHour() {
        let now = Date(timeIntervalSince1970: 1000)
        XCTAssertEqual(Plan.defaultDeparture(now: now).timeIntervalSince1970, 1800)
    }
}
