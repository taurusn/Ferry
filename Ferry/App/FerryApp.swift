import SwiftUI
import FerryKit

@main
struct FerryApp: App {
    @State private var model = AppModel.shared
    @Environment(\.scenePhase) private var scenePhase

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
        .preferredColorScheme(palette.isNight ? .dark : .light)
        .tint(palette.head)
        .animation(Tok.brandCurve, value: model.pairing == nil)
        .animation(Tok.brandCurve, value: model.hasMac)
    }
}
