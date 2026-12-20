import AVFoundation
import CarPlay
import UIKit

// Spike S0: can an app put moving video on the CarPlay screen, and what does
// the free signing team allow? One shared player feeds the phone and the car.

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        try? AVAudioSession.sharedInstance().setActive(true)
        NSLog("S0 launched")
        return true
    }
}

@MainActor
enum Clip {
    static let player: AVPlayer = {
        let url = Bundle.main.url(forResource: "clock", withExtension: "mp4")!
        let item = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: item)
        NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { _ in
            MainActor.assumeIsolated {
                player.seek(to: .zero)
                player.play()
            }
        }
        return player
    }()
}

final class VideoController: UIViewController {
    private let label: String
    private let playerLayer = AVPlayerLayer()
    private let caption = UILabel()

    init(label: String) {
        self.label = label
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        playerLayer.player = Clip.player
        playerLayer.videoGravity = .resizeAspect
        view.layer.addSublayer(playerLayer)
        caption.text = label
        caption.textColor = .white
        caption.font = .monospacedSystemFont(ofSize: 18, weight: .semibold)
        view.addSubview(caption)
        Clip.player.play()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        playerLayer.frame = view.bounds
        caption.frame = CGRect(x: 12, y: view.bounds.height - 34, width: view.bounds.width - 24, height: 24)
        NSLog("S0 \(label) bounds \(view.bounds.size) scale \(view.traitCollection.displayScale)")
    }
}

final class PhoneSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = VideoController(label: "phone")
        window.makeKeyAndVisible()
        self.window = window
    }
}

final class CarSceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    var interfaceController: CPInterfaceController?
    var carWindow: CPWindow?

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene, didConnect interfaceController: CPInterfaceController, to window: CPWindow) {
        NSLog("S0 car connected window \(window.bounds.size)")
        self.interfaceController = interfaceController
        self.carWindow = window
        window.rootViewController = VideoController(label: "car")
        let map = CPMapTemplate()
        map.automaticallyHidesNavigationBar = true
        interfaceController.setRootTemplate(map, animated: false, completion: nil)
    }

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene, didDisconnect interfaceController: CPInterfaceController, from window: CPWindow) {
        NSLog("S0 car disconnected")
        self.interfaceController = nil
        self.carWindow = nil
    }
}
