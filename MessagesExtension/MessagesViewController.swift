import BubbleCore
import BubbleUI
import Messages
import SwiftUI
import UIKit

/// The hero surface. A plan travels in the MSMessage URL; both people open the same card,
/// scrub the departure, and send it back on the same session, so the bubble in the thread
/// updates instead of stacking new ones.
final class MessagesViewController: MSMessagesAppViewController {
    private var model: PlanModel?
    private var modelSourceURL: URL?
    private var hosted: UIViewController?

    override func willBecomeActive(with conversation: MSConversation) {
        super.willBecomeActive(with: conversation)
        show(for: presentationStyle, conversation: conversation)
    }

    override func didTransition(to presentationStyle: MSMessagesAppPresentationStyle) {
        super.didTransition(to: presentationStyle)
        guard let conversation = activeConversation else { return }
        show(for: presentationStyle, conversation: conversation)
    }

    override func didSelect(_ message: MSMessage, conversation: MSConversation) {
        super.didSelect(message, conversation: conversation)
        show(for: presentationStyle, conversation: conversation)
    }

    /// Height of the live card in the transcript.
    override func contentSizeThatFits(_ size: CGSize) -> CGSize {
        CGSize(width: size.width, height: 150)
    }

    private func show(for style: MSMessagesAppPresentationStyle, conversation: MSConversation) {
        let root: AnyView
        switch resolveModel(conversation: conversation) {
        case .failure(let error):
            root = AnyView(InvalidPlanView(message: String(describing: error)))
        case .success(let model):
            switch style {
            case .transcript:
                root = AnyView(PlanCard(model: model)
                    .padding(12)
                    .task { if model.status == .idle { model.reload() } })
            case .expanded:
                root = AnyView(ScrollView {
                    PlanScreen(model: model, layout: .expanded, onSend: { [weak self] in self?.send() })
                })
            case .compact:
                fallthrough
            @unknown default:
                root = AnyView(ScrollView {
                    PlanScreen(model: model, layout: .compact,
                               onSend: { [weak self] in self?.send() },
                               onExpand: { [weak self] in self?.requestPresentationStyle(.expanded) })
                })
            }
        }
        embed(UIHostingController(rootView: root))
    }

    /// Reuse the model across compact/expanded transitions; rebuild when a different message is selected.
    private func resolveModel(conversation: MSConversation) -> Result<PlanModel, Error> {
        let url = conversation.selectedMessage?.url
        if let model, url == modelSourceURL { return .success(model) }
        do {
            let plan = try url.map(PlanCodec.plan(from:)) ?? Presets.defaultPlan()
            let model = PlanModel(plan: plan)
            self.model = model
            modelSourceURL = url
            return .success(model)
        } catch {
            return .failure(error)
        }
    }

    private func embed(_ child: UIViewController) {
        if let hosted {
            hosted.willMove(toParent: nil)
            hosted.view.removeFromSuperview()
            hosted.removeFromParent()
        }
        addChild(child)
        child.view.translatesAutoresizingMaskIntoConstraints = false
        child.view.backgroundColor = .clear
        view.addSubview(child.view)
        NSLayoutConstraint.activate([
            child.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            child.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            child.view.topAnchor.constraint(equalTo: view.topAnchor),
            child.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        child.didMove(toParent: self)
        hosted = child
    }

    private func send() {
        guard let conversation = activeConversation, let model else { return }
        let message = MSMessage(session: conversation.selectedMessage?.session ?? MSSession())
        message.url = PlanCodec.url(for: model.plan)
        message.summaryText = model.summary

        // Live layout renders PlanCard in the thread. The template is the fallback for
        // devices without the extension (and the notification preview).
        let fallback = MSMessageTemplateLayout()
        fallback.caption = "\(model.plan.from.name) → \(model.plan.to.name)"
        fallback.subcaption = model.summary
        let renderer = ImageRenderer(content: PlanCard(model: model).padding(12).frame(width: 340)
            .background(Color(uiColor: .systemBackground)))
        renderer.scale = UIScreen.main.scale
        fallback.image = renderer.uiImage
        message.layout = MSMessageLiveLayout(alternateLayout: fallback)

        conversation.insert(message) { [weak self] error in
            if let error {
                // Fail loudly: show it rather than dismissing as if it sent.
                DispatchQueue.main.async {
                    self?.embed(UIHostingController(rootView: InvalidPlanView(message: "Couldn't add to message: \(error.localizedDescription)")))
                }
            } else {
                DispatchQueue.main.async { self?.dismiss() }
            }
        }
    }
}

private struct InvalidPlanView: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "exclamationmark.triangle.fill")
            .foregroundStyle(.red)
            .padding()
    }
}
