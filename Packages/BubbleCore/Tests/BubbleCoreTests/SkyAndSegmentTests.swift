import XCTest
@testable import BubbleCore

final class SkyAndSegmentTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    let here = Coordinate(latitude: 39, longitude: -123)

    func c(pop: Double?, mm: Double? = 0, vis: Double? = 20_000, cloud: Double? = 10, temp: Double = 14) -> HourlyConditions {
        HourlyConditions(time: t0, temperatureC: temp, precipitationProbability: pop, precipitationMM: mm,
                         cloudCover: cloud, visibilityM: vis, isDay: true)
    }

    func bubble(_ i: Int, _ cond: HourlyConditions?) -> Bubble {
        Bubble(index: i, sample: RouteSample(coordinate: here, offset: Double(i) * 300, distance: Double(i)),
               arrival: t0 + Double(i) * 300, conditions: cond, score: nil)
    }

    func testSkyClassification() {
        XCTAssertEqual(Sky(c(pop: 60, mm: 1)), .rain)
        XCTAssertEqual(Sky(c(pop: 60, mm: 0)), .showers) // likely but trace amounts
        XCTAssertEqual(Sky(c(pop: 35)), .showers)
        XCTAssertEqual(Sky(c(pop: 0, vis: 800)), .fog)
        XCTAssertEqual(Sky(c(pop: 0, cloud: 90)), .cloudy)
        XCTAssertEqual(Sky(c(pop: 0, cloud: 50)), .partlyCloudy)
        XCTAssertEqual(Sky(c(pop: 0)), .clear)
        XCTAssertNil(Sky(c(pop: nil)))          // can't rule out rain
        XCTAssertNil(Sky(c(pop: 0, cloud: nil))) // dry but sky unknown
        XCTAssertEqual(Sky.clear.symbol(isDay: false), "moon.stars.fill")
    }

    func testSegmentsGroupByWetnessAndHaveNoGaps() {
        let bs = [bubble(0, c(pop: 0)), bubble(1, c(pop: 0, cloud: 90)), bubble(2, c(pop: 40)),
                  bubble(3, c(pop: 45)), bubble(4, c(pop: 0)), bubble(5, nil)]
        let segs = Segments.of(bs)
        XCTAssertEqual(segs.map(\.wetness), [.dry, .showers, .dry, nil])
        XCTAssertEqual(segs[0].endOffset, segs[1].startOffset)
        XCTAssertEqual(segs[1].firstIndex, 2)
        XCTAssertEqual(segs[1].lastIndex, 3)
        XCTAssertEqual(segs.last!.endOffset, 1500)
        XCTAssertNil(Segments.worst(bs)) // a stretch with no forecast
        XCTAssertEqual(Segments.worst(Array(bs.dropLast())), .showers)
    }

    func testTemperatureLabelsOnlyAtEndsAndChanges() {
        let temps = [14.0, 14.3, 14.6, 16.5, 16.4, 14.2, 14.1]
        let bs = temps.enumerated().map { bubble($0.offset, c(pop: 0, temp: $0.element)) }
        XCTAssertEqual(Segments.temperatureLabelIndices(bs), [0, 3, 5, 6])
    }

    func testShowersNowScoreClearlyBelowDry() {
        let dry = Scoring.score(c(pop: 0, temp: 16), mode: .drive)!
        let showers = Scoring.score(c(pop: 40, temp: 16), mode: .drive)!
        XCTAssertGreaterThan(dry - showers, 0.2)
    }
}
