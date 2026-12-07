import BubbleCore
import MapKit
import SwiftUI

public struct PlanScreen: View {
    public enum Layout { case compact, expanded }

    @ObservedObject var model: PlanModel
    let layout: Layout
    var onSend: (() -> Void)?
    var onExpand: (() -> Void)?

    @State private var camera: MapCameraPosition = .automatic

    public init(model: PlanModel, layout: Layout, onSend: (() -> Void)? = nil, onExpand: (() -> Void)? = nil) {
        self.model = model
        self.layout = layout
        self.onSend = onSend
        self.onExpand = onExpand
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            controls
            if layout == .expanded { map }
            PlanCard(model: model, standalone: false)
            if model.status == .ready {
                DepartureSlider(curve: model.curve, window: model.window,
                                verdict: model.verdict(departingAt:), compact: layout == .compact,
                                departure: $model.plan.departure)
            }
            if let onSend {
                Button(action: onSend) {
                    Label("Send plan", systemImage: "arrow.up.circle.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(model.status != .ready)
            }
        }
        .padding()
        .task { if model.status == .idle { model.reload() } }
    }

    private var controls: some View {
        HStack(spacing: 8) {
            placeMenu(model.plan.from) { model.plan.from = $0; model.reload() }
            Image(systemName: "arrow.right").foregroundStyle(.secondary)
            placeMenu(model.plan.to) { model.plan.to = $0; model.reload() }
            Spacer(minLength: 0)
            Picker("Mode", selection: Binding(get: { model.plan.mode },
                                              set: { model.plan.mode = $0; model.reload() })) {
                Image(systemName: "car.fill").tag(TravelMode.drive)
                Image(systemName: "figure.hiking").tag(TravelMode.hike)
            }
            .pickerStyle(.segmented)
            .frame(width: 96)
            if let onExpand {
                Button(action: onExpand) { Image(systemName: "map") }
                    .buttonStyle(.bordered)
            }
        }
    }

    private func placeMenu(_ current: Place, choose: @escaping (Place) -> Void) -> some View {
        Menu {
            ForEach(Presets.all) { p in Button(p.name) { choose(p) } }
        } label: {
            Text(current.name).font(.subheadline.weight(.medium)).lineLimit(1)
        }
    }

    private var map: some View {
        Map(position: $camera) {
            if model.routeCoordinates.count > 1 {
                MapPolyline(coordinates: model.routeCoordinates)
                    .stroke(.white.opacity(0.85), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            }
            let labeled = Segments.temperatureLabelIndices(model.bubbles)
            ForEach(model.bubbles) { b in
                Annotation("", coordinate: b.sample.coordinate.cl, anchor: .center) {
                    BubbleView(conditions: b.conditions, fahrenheit: model.usesFahrenheit, diameter: 32,
                               showsTemperature: labeled.contains(b.index))
                        .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
                }
            }
        }
        .mapStyle(.hybrid(elevation: .realistic))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .frame(minHeight: 260)
        .onChange(of: model.routeCoordinates.count) { camera = .automatic }
    }
}
