import SwiftUI
import AppKit
import Carbon

@main
struct FerryHostApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var host = HostController.shared

    var body: some Scene {
        // A lane's Debug host puts no second Ferry mark in the owner's menu bar (HostLane).
        MenuBarExtra(isInserted: .constant(!HostLane.on)) {
            MenuView().environment(host)
        } label: {
            Image(nsImage: MarkImage.menuBar(filled: host.activeSession != nil))
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        _ = HostController.shared
    }
}

/// The global pause hotkey ⌃⌥⌘P (PRD HOST-4). Carbon hotkeys need no extra permission.
final class Hotkey {
    private var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let action: @MainActor () -> Void
    nonisolated(unsafe) private static var current: Hotkey?

    init(action: @escaping @MainActor () -> Void) {
        self.action = action
        Hotkey.current = self
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { Hotkey.current?.action() } }
            return noErr
        }, 1, &spec, nil, &handler)
        let id = EventHotKeyID(signature: OSType(0x46525259), id: 1) // "FRRY"
        RegisterEventHotKey(UInt32(kVK_ANSI_P), UInt32(cmdKey | optionKey | controlKey), id, GetApplicationEventTarget(), 0, &ref)
    }

    deinit {
        if let ref { UnregisterEventHotKey(ref) }
        if let handler { RemoveEventHandler(handler) }
    }
}
