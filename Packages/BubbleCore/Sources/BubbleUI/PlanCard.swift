import BubbleCore
import SwiftUI

public struct StatusLine: View {
    let status: PlanModel.Status

    public var body: some View {
        switch status {
        case .idle, .ready:
            EmptyView()
        case .loading(let text):
            HStack(spacing: 6) { ProgressView().controlSize(.small); Text(text) }
                .font(.caption).foregroundStyle(.secondary)
        case .failed(let text):
            Label(text, systemImage: "exclamationmark.triangle.fill")
                .font(.caption).foregroundStyle(.red)
        }
    }
}

/// The compact card: header, route band, and best window. Also what renders in the transcript.
public struct PlanCard: View {
    @ObservedObject var model: PlanModel
    /// The plan screen already shows the route and best time in its controls and picker.
    var standalone: Bool

    public init(model: PlanModel, standalone: Bool = true) {
        self.model = model
        self.standalone = standalone
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if standalone { header }
            StatusLine(status: model.status)
            // Only once the forecast is in: placeholder "?" bubbles read as broken, not loading.
            if model.status == .ready {
                RouteBand(bubbles: model.bubbles, fahrenheit: model.usesFahrenheit)
            }
            if standalone, let w = model.window {
                Text("Best time to leave: \(When.range(w))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Image(systemName: model.plan.mode == .drive ? "car.fill" : "figure.hiking")
            Text("\(model.plan.from.name) → \(model.plan.to.name)")
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
            Spacer(minLength: 0)
            if model.status == .ready {
                Circle().fill(BubbleStyle.color(for: Segments.worst(model.bubbles))).frame(width: 10, height: 10)
            }
        }
    }
}
