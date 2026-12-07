import Foundation

/// Prototype forecast source: Open-Meteo needs no key, and one request covers every bubble.
/// A WeatherKit provider can replace it later behind the same `[Coordinate] -> [PointForecast]` shape.
public struct OpenMeteoClient: Sendable {
    public enum ClientError: Error, CustomStringConvertible {
        case emptyRequest
        case http(status: Int, body: String)
        case api(reason: String)
        case countMismatch(expected: Int, got: Int)
        case lengthMismatch(field: String, expected: Int, got: Int)

        public var description: String {
            switch self {
            case .emptyRequest: return "No coordinates to fetch a forecast for."
            case .http(let s, let b): return "Open-Meteo HTTP \(s): \(b)"
            case .api(let r): return "Open-Meteo error: \(r)"
            case .countMismatch(let e, let g): return "Open-Meteo returned \(g) locations, expected \(e)."
            case .lengthMismatch(let f, let e, let g): return "Open-Meteo '\(f)' has \(g) values, expected \(e)."
            }
        }
    }

    static let hourlyFields = ["temperature_2m", "precipitation_probability", "precipitation", "cloud_cover",
                               "visibility", "wind_speed_10m", "wind_direction_10m", "is_day"]

    public init() {}

    public func requestURL(for coordinates: [Coordinate], days: Int = 3) throws -> URL {
        guard !coordinates.isEmpty else { throw ClientError.emptyRequest }
        var c = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        c.queryItems = [
            .init(name: "latitude", value: coordinates.map { String(format: "%.4f", $0.latitude) }.joined(separator: ",")),
            .init(name: "longitude", value: coordinates.map { String(format: "%.4f", $0.longitude) }.joined(separator: ",")),
            .init(name: "hourly", value: Self.hourlyFields.joined(separator: ",")),
            .init(name: "forecast_days", value: String(days)),
            .init(name: "timeformat", value: "unixtime"),
            .init(name: "wind_speed_unit", value: "kmh"),
        ]
        return c.url!
    }

    public func fetch(_ coordinates: [Coordinate]) async throws -> [PointForecast] {
        let url = try requestURL(for: coordinates)
        let (data, response) = try await URLSession.shared.data(from: url)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            if let err = try? JSONDecoder().decode(APIError.self, from: data) { throw ClientError.api(reason: err.reason) }
            throw ClientError.http(status: http.statusCode, body: String(decoding: data.prefix(300), as: UTF8.self))
        }
        return try Self.decode(data, coordinates: coordinates)
    }

    /// Open-Meteo returns an array for several locations and a bare object for one.
    public static func decode(_ data: Data, coordinates: [Coordinate]) throws -> [PointForecast] {
        let decoder = JSONDecoder()
        if let err = try? decoder.decode(APIError.self, from: data), err.error {
            throw ClientError.api(reason: err.reason)
        }
        let responses: [Response]
        if let many = try? decoder.decode([Response].self, from: data) {
            responses = many
        } else {
            responses = [try decoder.decode(Response.self, from: data)]
        }
        guard responses.count == coordinates.count else {
            throw ClientError.countMismatch(expected: coordinates.count, got: responses.count)
        }
        return try zip(coordinates, responses).map { coord, r in
            PointForecast(coordinate: coord, hours: try r.hourly.conditions())
        }
    }

    struct APIError: Decodable {
        let error: Bool
        let reason: String
    }

    struct Response: Decodable {
        let hourly: Hourly
    }

    struct Hourly: Decodable {
        let time: [Int]
        let temperature: [Double?]
        let precipitationProbability: [Double?]
        let precipitation: [Double?]
        let cloudCover: [Double?]
        let visibility: [Double?]
        let windSpeed: [Double?]
        let windDirection: [Double?]
        let isDay: [Int?]

        enum CodingKeys: String, CodingKey {
            case time
            case temperature = "temperature_2m"
            case precipitationProbability = "precipitation_probability"
            case precipitation
            case cloudCover = "cloud_cover"
            case visibility
            case windSpeed = "wind_speed_10m"
            case windDirection = "wind_direction_10m"
            case isDay = "is_day"
        }

        func conditions() throws -> [HourlyConditions] {
            let n = time.count
            let lengths: [(String, Int)] = [
                ("temperature_2m", temperature.count), ("precipitation_probability", precipitationProbability.count),
                ("precipitation", precipitation.count), ("cloud_cover", cloudCover.count),
                ("visibility", visibility.count), ("wind_speed_10m", windSpeed.count),
                ("wind_direction_10m", windDirection.count), ("is_day", isDay.count),
            ]
            for (field, count) in lengths where count != n {
                throw ClientError.lengthMismatch(field: field, expected: n, got: count)
            }
            return (0..<n).map { i in
                HourlyConditions(
                    time: Date(timeIntervalSince1970: TimeInterval(time[i])),
                    temperatureC: temperature[i],
                    precipitationProbability: precipitationProbability[i],
                    precipitationMM: precipitation[i],
                    cloudCover: cloudCover[i],
                    visibilityM: visibility[i],
                    windSpeedKph: windSpeed[i],
                    windDirectionDeg: windDirection[i],
                    isDay: isDay[i].map { $0 == 1 })
            }
        }
    }
}
