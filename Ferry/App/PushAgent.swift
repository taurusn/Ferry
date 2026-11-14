import UIKit
import UserNotifications
import FerryKit

/// Lane push (PRD-code CODE-NOTE-2, CODE-NOTE-5, spike S13): registers this phone with each Mac that sends alerts
/// through Apple, and answers from a notification's actions without opening Ferry.
///
/// Actions in this order (review r2 R2-6): **Deny** first and not destructive, so an Apple Watch double tap, which runs
/// the first non-destructive action, can only deny; **Allow once** only when the whole command is on the alert
/// (review r1 F8), and only unlocked (R2-5); **Open in Ferry**.
@MainActor
final class PushAgent: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    private(set) static weak var shared: PushAgent?
    private var token: Data?
    /// Macs that serve `codePushFeature`, waiting for the token.
    private var waiting: [String: MacConnection] = [:]
    /// What was last registered with each Mac this launch, so a reconnect sends nothing new.
    private var registered: [String: Data] = [:]

    static var categories: Set<UNNotificationCategory> {
        let deny = UNNotificationAction(identifier: PushNames.deny, title: String(localized: "Deny"), options: [])
        let allow = UNNotificationAction(identifier: PushNames.allow, title: String(localized: "Allow once"), options: [.authenticationRequired])
        let open = UNNotificationAction(identifier: PushNames.openAction, title: String(localized: "Open in Ferry"), options: [.foreground])
        return [
            UNNotificationCategory(identifier: PushNames.approvalAllow, actions: [deny, allow, open], intentIdentifiers: []),
            UNNotificationCategory(identifier: PushNames.approval, actions: [deny, open], intentIdentifiers: []),
            UNNotificationCategory(identifier: PushNames.open, actions: [open], intentIdentifiers: []),
        ]
    }

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        PushAgent.shared = self
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.setNotificationCategories(Self.categories)
        // Already allowed: ask for the token at once, so a Mac's welcome finds it ready.
        Task {
            let s = await center.notificationSettings()
            if s.authorizationStatus == .authorized { application.registerForRemoteNotifications() }
        }
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        let changed = token != deviceToken
        token = deviceToken
        if changed { ConnectionLog.write("push token \(deviceToken.count) bytes") }
        flush()
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        ConnectionLog.write("push token failed \((error as NSError).code)")
    }

    /// A Mac's background push: alerts for asks answered or gone are removed. The completion runs on the main thread:
    /// UIKit asserts when a delegate's completion comes from the cooperative pool (simulator crash 10:54:49).
    func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable: Any],
                     fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        guard let f = userInfo["f"] as? [String: Any], let host = f["h"] as? String, let gone = f["gone"] as? [String] else {
            completionHandler(.noData)
            return
        }
        let done = MainCompletion(completionHandler)
        Task { @MainActor in
            await remove(host: host) { gone.contains($0) }
            done.call(.noData)
        }
    }

    // MARK: Registration

    /// Called on every welcome: a Mac that lists `codePushFeature`, with the Claude Code grant, gets this phone's push
    /// token and its push key for that Mac. The first time, iOS asks the owner whether Ferry may notify.
    func connected(_ c: MacConnection) {
        guard c.supportsCode, c.welcome?.features?.contains(codePushFeature) == true, c.permissions.contains(.codeAnswer) else { return }
        waiting[c.mac.hostID] = c
        Task {
            let center = UNUserNotificationCenter.current()
            var s = await center.notificationSettings()
            if s.authorizationStatus == .notDetermined {
                _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
                s = await center.notificationSettings()
            }
            ConnectionLog.write("push authorization \(s.authorizationStatus.rawValue)")
            guard s.authorizationStatus == .authorized || s.authorizationStatus == .provisional else { return }
            if token == nil { UIApplication.shared.registerForRemoteNotifications() }
            flush()
        }
    }

    private func flush() {
        guard let token else { return }
        for (host, c) in waiting {
            guard let keys = PushKeys.loadOrCreate(hostID: host, macKey: c.mac.publicKey) else {
                ConnectionLog.write("push key not stored")
                continue
            }
            let mark = token + keys.phone.publicKey
            guard registered[host] != mark else { waiting[host] = nil; continue }
            #if DEBUG
            let sandbox = true
            #else
            let sandbox = false
            #endif
            let reg = CodePushRegistration(token: token, publicKey: keys.phone.publicKey, sandbox: sandbox,
                                           topic: Bundle.main.bundleIdentifier ?? "com.hatim.ferry")
            waiting[host] = nil
            Task {
                do {
                    _ = try await c.run(.codePushRegister(reg))
                    registered[host] = mark
                    ConnectionLog.write("push registered with \(host.prefix(8))")
                } catch {
                    ConnectionLog.write("push register failed \(error)")
                }
            }
        }
    }

    /// The Mac's snapshot: alerts for asks it no longer holds go.
    func reconcile(host: String, open: [String]) {
        let keep = Set(open)
        Task { await remove(host: host) { !keep.contains($0) } }
    }

    private func remove(host: String, where gone: @Sendable (String) -> Bool) async {
        let center = UNUserNotificationCenter.current()
        let ids = await center.deliveredNotifications().compactMap { n -> String? in
            guard let f = n.request.content.userInfo[PushNames.info] as? [String: String], f["h"] == host, let ask = f["ask"], gone(ask) else { return nil }
            return n.request.identifier
        }
        if !ids.isEmpty { center.removeDeliveredNotifications(withIdentifiers: ids) }
    }

    // MARK: Presenting and answering

    /// While Ferry is open its own banner and cards show the ask (CODE-NOTE-1); the alert stays out of the way.
    /// Completion-handler forms on purpose: the `async` forms' generated thunks call UIKit's completion from the
    /// cooperative pool, and UIKit then asserts while updating the app snapshot (simulator crash 10:54:49). Here the
    /// completion is always called on the main thread, after the answer went (or failed).
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let done = MainCompletion(completionHandler)
        DispatchQueue.main.async { done.call([]) }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let action = response.actionIdentifier
        let content = response.notification.request.content
        let id = response.notification.request.identifier
        let done = MainCompletion<Void> { _ in completionHandler() }
        guard let f = content.userInfo[PushNames.info] as? [String: String], let host = f["h"], let ask = f["ask"], let digest = f["dg"] else {
            DispatchQueue.main.async { done.call(()) }
            return
        }
        let shown = Shown(id: id, title: content.title, subtitle: content.subtitle, body: content.body, category: content.categoryIdentifier,
                          thread: content.threadIdentifier, info: f)
        Task { @MainActor in
            switch action {
            case PushNames.deny:
                await self.answer(.deny(note: nil), host: host, ask: ask, digest: digest, shown: shown)
            case PushNames.allow:
                await self.answer(.allowOnce, host: host, ask: ask, digest: digest, shown: shown)
            case PushNames.openAction, UNNotificationDefaultActionIdentifier:
                self.openAsk(ask, host: host)
            default:
                break
            }
            ConnectionLog.write("push action \(action) done")
            done.call(())
        }
    }

    /// What the alert showed, to show it again with the reason when an answer could not go.
    struct Shown: Sendable {
        var id: String, title: String, subtitle: String, body: String, category: String, thread: String
        var info: [String: String]
    }

    /// A tap on the alert, or Open in Ferry: that ask's session opens in Code with its card on top (CODE-NOTE-2).
    /// Sheets over the mode close first, so the card can show; an alert from another paired Mac moves the phone there.
    private func openAsk(_ ask: String, host: String) {
        let app = AppModel.shared
        app.showMore = false
        app.showMacs = false
        if app.connection?.mac.hostID != host, let mac = app.macs.first(where: { $0.hostID == host }) { app.select(mac) }
        app.mode = .code
        ConnectionLog.write("push open ask=\(ask.prefix(8))")
        app.code.openAlert(ask)
    }

    /// Answers through a one-shot connection to the Mac that sent the alert (PRD INT-1), within the action's time.
    private func answer(_ decision: CodeDecision, host: String, ask: String, digest: String, shown: Shown) async {
        let started = Date()
        let word = decision == .allowOnce ? "allowOnce" : "deny"
        do {
            _ = try await OneShot.run(.codeAnswer(CodeAnswer(askID: ask, digest: digest, decision: decision)), hostID: host, limit: 8)
            ConnectionLog.write(String(format: "push answer %@ ask=%@ sent after=%.0fms", word, String(ask.prefix(8)), Date().timeIntervalSince(started) * 1000))
            UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [shown.id])
        } catch let f as CommandFailure where f.kind != .timedOut && f.kind != .cancelled && f.message != "Could not reach the Mac." {
            // The Mac answered and refused (answered elsewhere, no longer waiting, not allowed): say why, no actions.
            ConnectionLog.write("push answer \(word) ask=\(ask.prefix(8)) refused \(f.kind)")
            await post(shown, line: String(localized: "Not sent: \(f.message)"), keepActions: false)
        } catch {
            ConnectionLog.write(String(format: "push answer %@ ask=%@ out of reach after=%.0fms", word, String(ask.prefix(8)), Date().timeIntervalSince(started) * 1000))
            await post(shown, line: String(localized: "Not sent: your Mac is out of reach"), keepActions: true)
        }
    }

    /// The alert again, with one line on top; the item stays waiting (CODE-NOTE-2).
    private func post(_ s: Shown, line: String, keepActions: Bool) async {
        let c = UNMutableNotificationContent()
        c.title = s.title
        c.subtitle = s.subtitle
        c.body = "\(line)\n\(s.body)"
        c.threadIdentifier = s.thread
        c.categoryIdentifier = keepActions ? s.category : ""
        c.userInfo = [PushNames.info: s.info]
        c.interruptionLevel = .passive
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: s.id, content: c, trigger: nil))
    }
}

/// A UIKit completion handler carried to the main actor and called there once.
private final class MainCompletion<T>: @unchecked Sendable {
    private let body: (T) -> Void
    init(_ body: @escaping (T) -> Void) { self.body = body }
    @MainActor func call(_ value: T) { body(value) }
}
