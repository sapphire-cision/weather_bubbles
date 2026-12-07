import XCTest
@testable import BubbleCore

final class TripTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func testScoreNeedsTemperatureAndRainChance() {
        XCTAssertNil(Scoring.score(HourlyConditions(time: t0, temperatureC: 15), mode: .hike))
        XCTAssertNil(Scoring.tripScore([0.9, nil]))
        let dry = Scoring.score(HourlyConditions(time: t0, temperatureC: 16, precipitationProbability: 0,
                                                 precipitationMM: 0, visibilityM: 20_000, isDay: true), mode: .hike)!
        let wet = Scoring.score(HourlyConditions(time: t0, temperatureC: 16, precipitationProbability: 90,
                                                 precipitationMM: 3, visibilityM: 3_000, isDay: true), mode: .hike)!
        XCTAssertEqual(dry, 1, accuracy: 1e-9)
        XCTAssertLessThan(wet, 0.5)
    }

    func testBestWindowFindsTheDryStretch() {
        // Rain for the first 3 hours, dry after: the best departure is in the dry stretch.
        let here = Coordinate(latitude: 39, longitude: -123)
        let hours = (0..<8).map { h in
            HourlyConditions(time: t0 + Double(h) * 3600, temperatureC: 15,
                             precipitationProbability: h < 3 ? 80 : 0, precipitationMM: h < 3 ? 2 : 0,
                             visibilityM: 20_000, isDay: true)
        }
        let sample = RouteSample(coordinate: here, offset: 0, distance: 0)
        let plan = Plan(from: Place(name: "A", coordinate: here), to: Place(name: "B", coordinate: here),
                        departure: t0, mode: .hike)
        let trip = Trip(plan: plan, samples: [sample], forecasts: [PointForecast(coordinate: here, hours: hours)])
        let curve = trip.scoreCurve(from: t0)
        XCTAssertEqual(curve.first?.departure, t0)
        let w = Trip.bestWindow(in: curve)!
        XCTAssertGreaterThanOrEqual(w.start, t0 + 3 * 3600)
        XCTAssertGreaterThan(w.score, 0.98) // 15°C is 1° off the 16°C ideal, so not quite 1
        XCTAssertLessThanOrEqual(trip.score(departingAt: t0)!, 0.5) // full rain penalty alone costs half
    }

    func testDepartureRangeAccountsForTravelTime() {
        let here = Coordinate(latitude: 39, longitude: -123)
        let hours = (0...4).map { HourlyConditions(time: t0 + Double($0) * 3600, temperatureC: 15, precipitationProbability: 0) }
        let plan = Plan(from: Place(name: "A", coordinate: here), to: Place(name: "B", coordinate: here),
                        departure: t0, mode: .drive)
        let samples = [RouteSample(coordinate: here, offset: 0, distance: 0),
                       RouteSample(coordinate: here, offset: 3600, distance: 1)]
        let f = PointForecast(coordinate: here, hours: hours)
        let trip = Trip(plan: plan, samples: samples, forecasts: [f, f])
        let r = trip.departureRange(from: t0)!
        XCTAssertEqual(r.upperBound, t0 + 3 * 3600)
    }
}
