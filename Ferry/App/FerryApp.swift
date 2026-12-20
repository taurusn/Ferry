import SwiftUI
import FerryKit

@main
struct FerryApp: App {
    @State private var model = AppModel.shared
    /// Lane push: alerts through Apple and their actions (PRD-code CODE-NOTE-2).
    @UIApplicationDelegateAdaptor(PushAgent.self) private var pushAgent
    @Environment(\.scenePhase) private var scenePhase

    init() { NavigationLook.apply() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .onOpenURL { model.open(url: $0) }
                .onChange(of: scenePhase) { _, phase in model.scenePhase(phase) }
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = model.settings.appearance.palette(for: scheme)
        ZStack {
            WeaveBackground().ignoresSafeArea()
            if let flow = model.pairing {
                PairingView(flow: flow)
            } else if model.hasMac {
                MainShell()
            } else {
                OnboardingView()
            }
        }
        .environment(\.palette, palette)
        .preferredColorScheme(model.settings.appearance == .system ? nil : (palette.isNight ? .dark : .light))
        .tint(palette.head)
        .animation(Tok.brandCurve, value: model.pairing == nil)
        .animation(Tok.brandCurve, value: model.hasMac)
    }
}

/// Apple's own navigation bar, in Ferry's type and ink (lane threads T3: every control is the native one; only its
/// look follows Loom). Titles in Thmanyah, the colours from the tokens, resolving per Paper or Night through the
/// scheme Ferry sets; no bar background until content scrolls under it, so the weave shows through.
enum NavigationLook {
    @MainActor static func apply() {
        let ink = UIColor { $0.userInterfaceStyle == .dark ? UIColor(Tok.paper) : UIColor(Tok.ink) }
        let title = Tok.uiSans(17, medium: true)
        let large = Tok.uiSerif(32)
        let button = Tok.uiSans(17)
        func look(_ a: UINavigationBarAppearance) -> UINavigationBarAppearance {
            a.titleTextAttributes = [.font: UIFontMetrics(forTextStyle: .headline).scaledFont(for: title), .foregroundColor: ink]
            a.largeTitleTextAttributes = [.font: UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: large), .foregroundColor: ink]
            let b = UIBarButtonItemAppearance(style: .plain)
            b.normal.titleTextAttributes = [.font: UIFontMetrics(forTextStyle: .body).scaledFont(for: button)]
            a.buttonAppearance = b
            a.backButtonAppearance = b
            return a
        }
        let edge = UINavigationBarAppearance()
        edge.configureWithTransparentBackground()
        let standard = UINavigationBarAppearance()
        standard.configureWithDefaultBackground()
        let bar = UINavigationBar.appearance()
        bar.scrollEdgeAppearance = look(edge)
        bar.standardAppearance = look(standard)
        bar.compactAppearance = look(standard)
        bar.compactScrollEdgeAppearance = look(edge)
        let seg = UISegmentedControl.appearance()
        let segFont = Tok.uiSans(13, medium: true)
        seg.setTitleTextAttributes([.font: UIFontMetrics(forTextStyle: .subheadline).scaledFont(for: segFont)], for: .normal)
    }
}
