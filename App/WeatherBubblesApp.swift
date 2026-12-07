import BubbleCore
import BubbleUI
import SwiftUI

/// Host app. iMessage extensions must ship inside an app; this one also runs the plan screen
/// standalone, which makes iterating on the UI (and screenshots) quick.
///
/// Launch arguments for screenshots:
///   -messagesPreview   show the Messages drawer and thread card at their real sizes
///   -useBestTime       start on the best departure instead of now
@main
struct WeatherBubblesApp: App {
    @StateObject private var model = PlanModel(plan: Presets.defaultPlan())
    private let args = ProcessInfo.processInfo.arguments

    var body: some Scene {
        WindowGroup {
            Group {
                if args.contains("-messagesPreview") {
                    MessagesPreview(model: model)
                } else {
                    NavigationStack {
                        ScrollView { PlanScreen(model: model, layout: .expanded) }
                            .navigationTitle("Weather Bubbles")
                    }
                }
            }
            .onChange(of: model.window) { _, window in
                if args.contains("-useBestTime"), let best = window?.best { model.plan.departure = best }
            }
        }
    }
}

/// Mimics a Messages thread: the live card in a bubble, and the compact drawer below.
/// Sizes match the extension (transcript card 150pt tall, drawer about 330pt).
private struct MessagesPreview: View {
    @ObservedObject var model: PlanModel

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .trailing, spacing: 6) {
                    Text("thread card").font(.caption2).foregroundStyle(.secondary)
                    PlanCard(model: model)
                        .padding(12)
                        .frame(width: 300, height: 150, alignment: .top)
                        .background(RoundedRectangle(cornerRadius: 18).fill(Color(.secondarySystemBackground)))
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding()
            }
            Divider()
            Text("compact drawer").font(.caption2).foregroundStyle(.secondary).padding(.top, 4)
            ScrollView {
                PlanScreen(model: model, layout: .compact, onSend: {}, onExpand: {})
            }
            .frame(height: 330)
            .background(Color(.systemGroupedBackground))
        }
    }
}
