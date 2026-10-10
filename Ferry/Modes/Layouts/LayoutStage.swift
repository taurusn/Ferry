import SwiftUI
import UIKit
import FerryKit

/// Presents a playing layout or the editor full screen, over the bottom bar and the top band, turned to the
/// layout's orientation (LAY-15).
///
/// It is a UIKit presentation rather than a SwiftUI cover so the presented screen can own the orientation,
/// hide the home indicator, and defer the system's edge gestures while a game is held.
@MainActor
enum LayoutStage {
    enum Kind: Equatable {
        case play(UUID)
        case edit(UUID)
    }

    private static weak var current: StageController?
    /// The orientation the app had before the stage turned it, to turn back to afterwards.
    private static var before: UIInterfaceOrientation?

    static var kind: Kind? { current?.kind }

    static func show(_ kind: Kind, orientation: LayoutOrientation, @ViewBuilder content: () -> some View) {
        if let c = current {
            // Already on stage: swap what it shows.
            c.kind = kind
            c.rootView = AnyView(StageRoot(playing: kind.isPlay) { content() })
            c.orient(orientation)
            return
        }
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive }) ?? UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = scene.windows.first(where: \.isKeyWindow) ?? scene.windows.first,
              var top = window.rootViewController else { return }
        while let p = top.presentedViewController, !p.isBeingDismissed { top = p }
        // Only a layout that turns the screen turns it back; "Either" follows the phone throughout.
        before = orientation == .any ? nil : scene.effectiveGeometry.interfaceOrientation
        let vc = StageController(rootView: AnyView(StageRoot(playing: kind.isPlay) { content() }))
        vc.kind = kind
        vc.mask = StageController.mask(for: orientation)
        vc.modalPresentationStyle = .fullScreen
        vc.modalTransitionStyle = .crossDissolve
        current = vc
        top.present(vc, animated: true) { vc.orient(orientation) }
    }

    /// Turns the stage to a new orientation while editing.
    static func orient(_ o: LayoutOrientation) {
        current?.orient(o)
    }

    static func dismiss() {
        guard let c = current else { return }
        current = nil
        let presenter = c.presentingViewController
        let scene = c.view.window?.windowScene
        let back = before
        before = nil
        c.dismiss(animated: true) {
            presenter?.setNeedsUpdateOfSupportedInterfaceOrientations()
            // A one-time request, not a lock: turning the phone afterwards rotates the app as usual.
            if let scene, let back, back != .unknown, scene.effectiveGeometry.interfaceOrientation != back {
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: back.mask)) { _ in }
            }
        }
    }
}

extension UIInterfaceOrientation {
    var mask: UIInterfaceOrientationMask {
        switch self {
        case .landscapeLeft: .landscapeLeft
        case .landscapeRight: .landscapeRight
        case .portraitUpsideDown: .portraitUpsideDown
        default: .portrait
        }
    }
}

extension LayoutStage.Kind {
    var isPlay: Bool { if case .play = self { true } else { false } }
}

final class StageController: UIHostingController<AnyView> {
    var kind: LayoutStage.Kind = .play(UUID()) {
        didSet {
            setNeedsUpdateOfHomeIndicatorAutoHidden()
            setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
            setNeedsStatusBarAppearanceUpdate()
        }
    }
    var mask: UIInterfaceOrientationMask = .allButUpsideDown

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { mask }
    override var prefersHomeIndicatorAutoHidden: Bool { kind.isPlay }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { kind.isPlay ? .all : [] }
    override var prefersStatusBarHidden: Bool { kind.isPlay }

    static func mask(for o: LayoutOrientation) -> UIInterfaceOrientationMask {
        switch o {
        case .portrait: .portrait
        case .landscape: .landscape
        case .any: UIDevice.current.userInterfaceIdiom == .pad ? .all : .allButUpsideDown
        }
    }

    func orient(_ o: LayoutOrientation) {
        mask = Self.mask(for: o)
        setNeedsUpdateOfSupportedInterfaceOrientations()
        guard o != .any, let scene = view.window?.windowScene else { return }
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { _ in }
    }
}

/// The app's environment on stage: the model, and the palette the person chose.
struct StageRoot<Content: View>: View {
    var playing: Bool
    @ViewBuilder var content: Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = AppModel.shared.settings.appearance.palette(for: scheme)
        content
            .environment(AppModel.shared)
            .environment(\.palette, palette)
            .tint(palette.head)
            .preferredColorScheme(playing ? nil : (palette.isNight ? .dark : .light))
    }
}
