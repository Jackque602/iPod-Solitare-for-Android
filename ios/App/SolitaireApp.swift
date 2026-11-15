import SwiftUI
import UIKit

@main
struct SolitaireApp: App {
    @StateObject private var viewModel = GameViewModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            GameView(viewModel: viewModel)
                .dialogHost(viewModel)
                .background(ShakeDetector())
                // nil follows the system; light/dark force the choice.
                .preferredColorScheme(viewModel.settings.appearance.colorScheme)
                .onAppear { viewModel.onForeground() }
                .onChange(of: scenePhase) { _, phase in
                    switch phase {
                    case .active: viewModel.onForeground()
                    case .background, .inactive: viewModel.onBackground()
                    @unknown default: break
                    }
                }
        }
    }
}

/// Shake to undo - the iOS equivalent of the Android build's
/// back-button-undoes-a-move behaviour. Motion events travel the UIKit
/// responder chain, so a tiny hosted view controller listens for them and
/// rebroadcasts as a notification the board picks up.
struct ShakeDetector: UIViewControllerRepresentable {

    final class ShakeViewController: UIViewController {
        override var canBecomeFirstResponder: Bool { true }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            becomeFirstResponder()
        }

        override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
            super.motionEnded(motion, with: event)
            guard motion == .motionShake else { return }
            NotificationCenter.default.post(name: .deviceDidShake, object: nil)
        }
    }

    func makeUIViewController(context: Context) -> ShakeViewController {
        ShakeViewController()
    }

    func updateUIViewController(_ uiViewController: ShakeViewController, context: Context) {}
}
