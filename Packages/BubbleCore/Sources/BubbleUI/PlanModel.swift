import BubbleCore
import Foundation
import MapKit
import SwiftUI

@MainActor
public final class PlanModel: ObservableObject {
    public enum Status: Equatable {
        case idle
        case loading(String)
        case ready
        case failed(String)
    }

    @Published public var plan: Plan
    @Published public private(set) var status: Status = .idle
    @Published public private(set) var trip: Trip?
    @Published public private(set) var routeCoordinates: [CLLocationCoordinate2D] = []
    @Published public private(set) var curve: [CurvePoint] = []
    @Published public private(set) var window: DepartureWindow?

    private let client = OpenMeteoClient()
    private var loadTask: Task<Void, Never>?

    public init(plan: Plan) {
        self.plan = plan
    }

    public var usesFahrenheit: Bool { Locale.current.measurementSystem == .us }

    public var bubbles: [Bubble] { trip?.bubbles(departingAt: plan.departure) ?? [] }

    /// Call after changing places or mode. Departure changes need no reload.
    public func reload() {
        loadTask?.cancel()
        let plan = self.plan
        loadTask = Task { await load(plan) }
    }

    private func load(_ plan: Plan) async {
        trip = nil
        routeCoordinates = []
        curve = []
        window = nil
        do {
            status = .loading("Finding route…")
            let (coords, travelTime) = try await Self.route(for: plan)
            try Task.checkCancellation()
            routeCoordinates = coords
            let points = coords.map { Coordinate(latitude: $0.latitude, longitude: $0.longitude) }
            let samples = try RouteSampler.sample(points: points, travelTime: travelTime,
                                                  interval: RouteSampler.interval(forTravelTime: travelTime))
            status = .loading("Forecasting \(samples.count) points…")
            let forecasts = try await client.fetch(samples.map(\.coordinate))
            try Task.checkCancellation()

            let trip = Trip(plan: plan, samples: samples, forecasts: forecasts)
            let now = Date()
            self.trip = trip
            curve = trip.scoreCurve(from: now)
            window = Trip.bestWindow(in: curve)
            // A shared plan can be stale or past the forecast; snap it onto the slider.
            if let range = trip.departureRange(from: now) {
                if !range.contains(self.plan.departure) { self.plan.departure = window?.best ?? range.lowerBound }
                self.plan.departure = nearestCurveDeparture(to: self.plan.departure) ?? self.plan.departure
                status = .ready
            } else {
                status = .failed("The forecast doesn't cover this trip's travel time.")
            }
        } catch is CancellationError {
            // A newer load replaced this one.
        } catch {
            status = .failed(String(describing: error))
        }
    }

    public func nearestCurveDeparture(to date: Date) -> Date? {
        curve.min { abs($0.departure.timeIntervalSince(date)) < abs($1.departure.timeIntervalSince(date)) }?.departure
    }

    static func route(for plan: Plan) async throws -> ([CLLocationCoordinate2D], TimeInterval) {
        let request = MKDirections.Request()
        request.source = mapItem(plan.from)
        request.destination = mapItem(plan.to)
        request.transportType = plan.mode == .drive ? .automobile : .walking
        let response = try await MKDirections(request: request).calculate()
        guard let route = response.routes.first else { throw RouteError.noRoute }
        let polyline = route.polyline
        var coords = [CLLocationCoordinate2D](repeating: kCLLocationCoordinate2DInvalid, count: polyline.pointCount)
        polyline.getCoordinates(&coords, range: NSRange(location: 0, length: polyline.pointCount))
        return (coords, route.expectedTravelTime)
    }

    static func mapItem(_ place: Place) -> MKMapItem {
        let item: MKMapItem
        if #available(iOS 26, macOS 26, watchOS 26, *) {
            item = MKMapItem(location: CLLocation(latitude: place.coordinate.latitude,
                                                  longitude: place.coordinate.longitude), address: nil)
        } else {
            item = MKMapItem(placemark: MKPlacemark(coordinate: place.coordinate.cl))
        }
        item.name = place.name
        return item
    }

    /// Plain-words read of a departure, from the wettest stretch along the route.
    public func verdict(departingAt d: Date) -> String {
        guard let trip else { return "" }
        let bubbles = trip.bubbles(departingAt: d)
        guard let worst = Segments.worst(bubbles) else { return "Forecast doesn't cover the whole way" }
        let whole = Segments.of(bubbles).count == 1
        switch worst {
        case .dry:
            // Darkness is the usual reason a dry departure still isn't the best one.
            let dark = bubbles.filter { $0.conditions?.isDay == false }.count
            if dark == bubbles.count { return "Dry, but in the dark" }
            if dark > 0 { return "Dry, but partly in the dark" }
            return "Dry, in daylight"
        case .fog, .showers, .rain:
            return "\(worst.label) \(whole ? "the whole way" : "on part of the way")"
        }
    }

    /// One line for the message caption and notifications.
    public var summary: String {
        let time = plan.departure.formatted(.dateTime.weekday(.abbreviated).hour().minute())
        var s = "\(plan.from.name) → \(plan.to.name), leave \(time)"
        if let worst = bubbles.compactMap(\.conditions).max(by: {
            ($0.precipitationProbability ?? 0) < ($1.precipitationProbability ?? 0)
        }), let t = worst.temperatureC {
            s += " · \(Describe.label(worst)) \(Describe.temperature(t, fahrenheit: usesFahrenheit))"
        }
        return s
    }
}

extension Coordinate {
    public var cl: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }
}
