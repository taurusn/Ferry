import AppKit
import ApplicationServices
import FerryKit

/// Watches which app is in front and which text field has focus, through Accessibility (PRD KEY-4, HOST-8).
///
/// One observer per front app, recreated on every switch with an immediate query; focus must be stable for
/// 250 ms before the phone hears about it; calls time out; secure fields are never reported.
@MainActor
final class FocusWatcher {
    var onFrontApp: ((String, String) -> Void)?
    var onFocus: ((FocusedField?) -> Void)?
    /// The caret or selection moved for a reason other than Ferry's own typing: end the typing epoch.
    var onSelectionMoved: (() -> Void)?
    /// When Ferry last typed, so its own caret moves are not mistaken for someone else's.
    var lastTyping: () -> TimeInterval = { 0 }

    private var observer: AXObserver?
    private var app: AXUIElement?
    private var pid: pid_t = 0
    private var focused: AXUIElement?
    private var reported: String?
    private var pending: DispatchWorkItem?
    private var token: NSObjectProtocol?

    static let textRoles: Set<String> = ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"]

    func start() {
        token = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { self.frontAppChanged(app) }
        }
        frontAppChanged(NSWorkspace.shared.frontmostApplication)
    }

    private func frontAppChanged(_ running: NSRunningApplication?) {
        guard let running, running.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        onFrontApp?(running.bundleIdentifier ?? "", running.localizedName ?? "")
        attach(to: running)
    }

    private func attach(to running: NSRunningApplication) {
        if let observer { CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode) }
        observer = nil
        focused = nil
        pid = running.processIdentifier
        let appElement = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(appElement, 0.25)
        // Chromium and Electron build their accessibility tree only when asked.
        AXUIElementSetAttributeValue(appElement, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        app = appElement
        var obs: AXObserver?
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        guard AXObserverCreate(pid, { _, element, notification, refcon in
            guard let refcon else { return }
            let watcher = Unmanaged<FocusWatcher>.fromOpaque(refcon).takeUnretainedValue()
            let name = notification as String
            MainActor.assumeIsolated { watcher.notified(name, element) }
        }, &obs) == .success, let obs else {
            schedule(nil)
            return
        }
        observer = obs
        AXObserverAddNotification(obs, appElement, kAXFocusedUIElementChangedNotification as CFString, refcon)
        AXObserverAddNotification(obs, appElement, kAXSelectedTextChangedNotification as CFString, refcon)
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(obs), .defaultMode)
        queryFocus()
    }

    private func notified(_ name: String, _ element: AXUIElement) {
        if name == kAXFocusedUIElementChangedNotification as String {
            queryFocus()
        } else if name == kAXSelectedTextChangedNotification as String {
            if ProcessInfo.processInfo.systemUptime - lastTyping() > 0.35 { onSelectionMoved?() }
        }
    }

    private func queryFocus() {
        guard let app else { return }
        var value: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &value)
        guard err == .success, let v = value, CFGetTypeID(v) == AXUIElementGetTypeID() else {
            focused = nil
            schedule(nil)
            return
        }
        let element = v as! AXUIElement
        focused = element
        schedule(describe(element))
    }

    /// A text-capable, non-secure element, or nil.
    private func describe(_ e: AXUIElement) -> FocusedField? {
        let role = string(e, kAXRoleAttribute) ?? ""
        let subrole = string(e, kAXSubroleAttribute) ?? ""
        if subrole == "AXSecureTextField" || role == "AXSecureTextField" { return nil }
        var isText = FocusWatcher.textRoles.contains(role) || FocusWatcher.textRoles.contains(subrole)
        if !isText {
            // Editable web content and custom editors: a settable value with a selection.
            var settable: DarwinBoolean = false
            var range: CFTypeRef?
            if AXUIElementIsAttributeSettable(e, kAXValueAttribute as CFString, &settable) == .success, settable.boolValue,
               AXUIElementCopyAttributeValue(e, kAXSelectedTextRangeAttribute as CFString, &range) == .success {
                isText = true
            }
        }
        guard isText else { return nil }
        let label = string(e, kAXPlaceholderValueAttribute) ?? string(e, kAXDescriptionAttribute)
            ?? string(e, kAXTitleAttribute) ?? string(e, kAXRoleDescriptionAttribute) ?? "text field"
        let running = NSRunningApplication(processIdentifier: pid)
        return FocusedField(id: "\(pid):\(CFHash(e)):\(role)", appName: running?.localizedName ?? "",
                            appBundleID: running?.bundleIdentifier ?? "", label: String(label.prefix(40)))
    }

    private func string(_ e: AXUIElement, _ attr: String) -> String? {
        var v: CFTypeRef?
        guard AXUIElementCopyAttributeValue(e, attr as CFString, &v) == .success, let s = v as? String, !s.isEmpty else { return nil }
        return s
    }

    /// Reports only after focus has held still for 250 ms.
    private func schedule(_ field: FocusedField?) {
        pending?.cancel()
        let w = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self, field?.id != self.reported else { return }
                self.reported = field?.id
                self.onFocus?(field)
            }
        }
        pending = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: w)
    }

    var current: FocusedField? { focused.flatMap(describe) }
}
