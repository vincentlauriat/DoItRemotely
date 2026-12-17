import UIKit
import DoItRemotelyCore

// The iOS side of the remote resolution: the viewport read from the screen. Everything else
// (`RemoteResolution.swift`, `SSHRemoteDisplayAdjuster`) is shared with the Mac. No quit hook: a
// session closed in the app restores; an app killed in the background restores at the next launch
// (`SessionManager.retryPendingResolutionRestores`).

extension ClientViewport {
    /// The screen of the foreground scene (the screen, not the window: on iPad the session window
    /// opens after the adaptation, and Split View shares the screen), as held now (`UIScreen.bounds`
    /// follows the interface orientation), ×2 on iPhone (`ClientViewport.touchScreen`).
    @MainActor
    static func sessionWindowOnCurrentScreen() -> ClientViewport? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
        else { return nil }
        let bounds = scene.screen.bounds
        let enlargement = scene.traitCollection.userInterfaceIdiom == .phone ? phoneEnlargement : 1
        return .touchScreen(width: bounds.width, height: bounds.height, scale: scene.screen.scale,
                            enlargement: enlargement)
    }
}
