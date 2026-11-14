import UserNotifications
import FerryKit

/// Lane push (PRD-code CODE-NOTE-2, spike S13): opens the alert Ferry Host sealed to this phone and shows the
/// session, the command when it fits whole, and the actions. A push it cannot open shows one plain line and no
/// actions (risk 11: an extension cannot drop a notification).
final class NotificationService: UNNotificationServiceExtension, @unchecked Sendable {
    private var handler: ((UNNotificationContent) -> Void)?
    private var content: UNMutableNotificationContent?
    private let lock = NSLock()

    override func didReceive(_ request: UNNotificationRequest, withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void) {
        lock.lock()
        handler = contentHandler
        lock.unlock()
        guard let mutable = request.content.mutableCopy() as? UNMutableNotificationContent else {
            contentHandler(request.content)
            return
        }
        lock.lock()
        content = mutable
        lock.unlock()
        guard let alert = Self.open(mutable.userInfo) else {
            plain(mutable)
            finish(mutable)
            return
        }
        mutable.title = alert.what
        mutable.subtitle = "\(alert.sessionTitle) · \(alert.account)"
        var body: [String] = []
        if alert.whole, let c = alert.command {
            body.append(c)
        } else if alert.kind == .permission {
            body.append(alert.summary ?? String(localized: "Open Ferry to read the whole command."))
        } else {
            body.append(alert.summary ?? String(localized: "Open Ferry to answer."))
        }
        if let d = alert.danger { body.append(d) }
        mutable.body = body.joined(separator: "\n")
        mutable.threadIdentifier = "code.\(alert.hostID)"
        switch alert.kind {
        case .permission: mutable.categoryIdentifier = alert.whole && alert.command != nil ? PushNames.approvalAllow : PushNames.approval
        case .question, .plan: mutable.categoryIdentifier = PushNames.open
        }
        // Only what an action needs; the sealed box itself is not kept.
        mutable.userInfo = [PushNames.info: ["h": alert.hostID, "ask": alert.askID, "dg": alert.digest, "kind": alert.kind.rawValue]]
        // Alerts for asks no longer open on that Mac go (answered at the Mac or on another phone).
        let open = Set(alert.open), host = alert.hostID
        UNUserNotificationCenter.current().getDeliveredNotifications { [self] list in
            let stale = list.filter { n in
                guard let f = n.request.content.userInfo[PushNames.info] as? [String: String], f["h"] == host, let ask = f["ask"] else { return false }
                return !open.contains(ask)
            }.map(\.request.identifier)
            if !stale.isEmpty { UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: stale) }
            if let c = current() { finish(c) }
        }
    }

    override func serviceExtensionTimeWillExpire() {
        // Out of time: the plain line, never actions on content that was not opened.
        guard let c = current() else { return }
        plain(c)
        finish(c)
    }

    private func current() -> UNMutableNotificationContent? {
        lock.lock()
        defer { lock.unlock() }
        return content
    }

    private func plain(_ c: UNMutableNotificationContent) {
        c.title = "Ferry"
        c.subtitle = ""
        c.body = String(localized: "Ferry received a notification it could not read.")
        c.categoryIdentifier = ""
        c.userInfo = [:]
    }

    private func finish(_ c: UNNotificationContent) {
        lock.lock()
        let h = handler
        handler = nil
        lock.unlock()
        h?(c)
    }

    /// The sealed content, or nil when anything about it is wrong.
    static func open(_ info: [AnyHashable: Any]) -> CodePushAlert? {
        guard let f = info["f"] as? [String: Any], (f["v"] as? Int) == 1, let host = f["h"] as? String,
              let e = (f["e"] as? String).flatMap({ Data(base64Encoded: $0) }),
              let b = (f["b"] as? String).flatMap({ Data(base64Encoded: $0) }),
              let keys = PushKeys.load(hostID: host),
              let plain = try? PushSeal.open(b, ephemeral: e, phone: keys.phone, macKey: keys.macKey),
              let alert = try? WireJSON.decode(CodePushAlert.self, from: plain), alert.hostID == host else { return nil }
        return alert
    }
}
