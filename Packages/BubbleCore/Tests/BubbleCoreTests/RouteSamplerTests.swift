import XCTest
@testable import BubbleCore

final class RouteSamplerTests: XCTestCase {
    let a = Coordinate(latitude: 39.0, longitude: -123.0)
    let b = Coordinate(latitude: 39.1, longitude: -123.0)
    let c = Coordinate(latitude: 39.1, longitude: -123.1)

    func testSamplesStartAndEndAtRouteEnds() throws {
        let s = try RouteSampler.sample(points: [a, b, c], travelTime: 3600, interval: 600)
        XCTAssertEqual(s.first?.coordinate, a)
        XCTAssertEqual(s.last!.coordinate.latitude, c.latitude, accuracy: 1e-9)
        XCTAssertEqual(s.last!.coordinate.longitude, c.longitude, accuracy: 1e-9)
        XCTAssertEqual(s.map(\.offset), [0, 600, 1200, 1800, 2400, 3000, 3600])
    }

    func testDropsNearDuplicateBeforeDestination() throws {
        // 0, 600, 1200 then destination at 1300: 1200 is only 100s away, so it's dropped.
        let s = try RouteSampler.sample(points: [a, b], travelTime: 1300, interval: 600)
        XCTAssertEqual(s.map(\.offset), [0, 600, 1300])
    }

    func testMidpointIsHalfwayAlongDistance() throws {
        let s = try RouteSampler.sample(points: [a, b], travelTime: 1000, interval: 500)
        XCTAssertEqual(s[1].coordinate.latitude, 39.05, accuracy: 1e-6)
    }

    func testRejectsBadInput() {
        XCTAssertThrowsError(try RouteSampler.sample(points: [a], travelTime: 10, interval: 5)) {
            XCTAssertEqual($0 as? RouteError, .tooFewPoints(1))
        }
        XCTAssertThrowsError(try RouteSampler.sample(points: [a, b], travelTime: 0, interval: 5))
        XCTAssertThrowsError(try RouteSampler.sample(points: [a, a], travelTime: 10, interval: 5)) {
            XCTAssertEqual($0 as? RouteError, .zeroLength)
        }
    }

    func testIntervalIsAtLeastFiveMinutes() {
        XCTAssertEqual(RouteSampler.interval(forTravelTime: 600), 300)
        XCTAssertEqual(RouteSampler.interval(forTravelTime: 2 * 3600, targetCount: 8), 900)
    }
}
