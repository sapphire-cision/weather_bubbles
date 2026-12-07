import XCTest
@testable import BubbleCore

final class ForecastTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    let here = Coordinate(latitude: 39, longitude: -123)

    func testInterpolatesBetweenHours() {
        let f = PointForecast(coordinate: here, hours: [
            HourlyConditions(time: t0, temperatureC: 10, precipitationProbability: 0, windDirectionDeg: 350),
            HourlyConditions(time: t0 + 3600, temperatureC: 20, precipitationProbability: 50, windDirectionDeg: 10),
        ])
        let c = f.conditions(at: t0 + 1800)!
        XCTAssertEqual(c.temperatureC!, 15, accuracy: 1e-9)
        XCTAssertEqual(c.precipitationProbability!, 25, accuracy: 1e-9)
        XCTAssertEqual(c.windDirectionDeg!, 0, accuracy: 1e-9) // wraps through north, not via 180
        XCTAssertNil(c.visibilityM) // missing stays missing
    }

    func testOutsideRangeIsNil() {
        let f = PointForecast(coordinate: here, hours: [HourlyConditions(time: t0, temperatureC: 10)])
        XCTAssertNil(f.conditions(at: t0 - 1))
        XCTAssertNil(f.conditions(at: t0 + 1))
        XCTAssertNotNil(f.conditions(at: t0))
    }

    func testDecodesMultiLocationResponse() throws {
        let json = """
        [{"hourly":{"time":[1800000000,1800003600],"temperature_2m":[10.5,null],
          "precipitation_probability":[20,40],"precipitation":[0,0.4],"cloud_cover":[100,90],
          "visibility":[19000,2400],"wind_speed_10m":[5,8],"wind_direction_10m":[180,200],"is_day":[1,0]}},
         {"hourly":{"time":[1800000000],"temperature_2m":[9],"precipitation_probability":[10],
          "precipitation":[0],"cloud_cover":[50],"visibility":[20000],"wind_speed_10m":[3],
          "wind_direction_10m":[90],"is_day":[1]}}]
        """.data(using: .utf8)!
        let other = Coordinate(latitude: 39.1, longitude: -123.1)
        let out = try OpenMeteoClient.decode(json, coordinates: [here, other])
        XCTAssertEqual(out.count, 2)
        XCTAssertEqual(out[0].hours[0].temperatureC, 10.5)
        XCTAssertNil(out[0].hours[1].temperatureC)
        XCTAssertEqual(out[0].hours[1].isDay, false)
        XCTAssertEqual(out[1].coordinate, other)
    }

    func testDecodeRejectsCountMismatchAndApiError() {
        let one = """
        {"hourly":{"time":[1],"temperature_2m":[1],"precipitation_probability":[1],"precipitation":[0],
         "cloud_cover":[1],"visibility":[1],"wind_speed_10m":[1],"wind_direction_10m":[1],"is_day":[1]}}
        """.data(using: .utf8)!
        XCTAssertThrowsError(try OpenMeteoClient.decode(one, coordinates: [here, here]))
        let err = #"{"error":true,"reason":"Latitude must be in range"}"#.data(using: .utf8)!
        XCTAssertThrowsError(try OpenMeteoClient.decode(err, coordinates: [here]))
    }

    func testDecodeRejectsRaggedArrays() {
        let ragged = """
        {"hourly":{"time":[1,2],"temperature_2m":[1],"precipitation_probability":[1,1],"precipitation":[0,0],
         "cloud_cover":[1,1],"visibility":[1,1],"wind_speed_10m":[1,1],"wind_direction_10m":[1,1],"is_day":[1,1]}}
        """.data(using: .utf8)!
        XCTAssertThrowsError(try OpenMeteoClient.decode(ragged, coordinates: [here]))
    }
}
