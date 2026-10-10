import AppKit
import Carbon
import Synchronization

/// Which characters the Mac's current keyboard layout can type with one key plus at most Shift and Option,
/// and no dead key (PRD KEY-2). Rebuilt when the input source changes. An input method (Japanese, Chinese)
/// turns the map off, because it would intercept raw keys.
final class KeyboardLayoutMap: Sendable {
    private let map = Mutex<[Character: (UInt16, CGEventFlags)]>([:])
    private let inputSourceName = Mutex<String>("")

    init() {
        rebuild()
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil, queue: nil
        ) { [weak self] _ in self?.rebuild() }
    }

    var currentSourceName: String { inputSourceName.withLock { $0 } }

    func lookup(_ ch: Character) -> (UInt16, CGEventFlags)? {
        map.withLock { $0[ch] }
    }

    func rebuild() {
        var built: [Character: (UInt16, CGEventFlags)] = [:]
        defer { map.withLock { $0 = built } }

        guard let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { return }
        let name = KeyboardLayoutMap.string(current, kTISPropertyLocalizedName) ?? "?"
        inputSourceName.withLock { $0 = name }
        if let type = KeyboardLayoutMap.string(current, kTISPropertyInputSourceType),
           type == (kTISTypeKeyboardInputMethodModeEnabled as String) || type == (kTISTypeKeyboardInputMode as String) {
            return
        }
        guard let layoutSource = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let raw = TISGetInputSourceProperty(layoutSource, kTISPropertyUnicodeKeyLayoutData) else { return }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
        let kbType = UInt32(LMGetKbdType())
        // Fewest modifiers first, so "a" maps to the plain key, not Option-something.
        let combos: [(UInt32, CGEventFlags)] = [
            (0, []), (UInt32(shiftKey >> 8), .maskShift),
            (UInt32(optionKey >> 8), .maskAlternate), (UInt32((shiftKey | optionKey) >> 8), [.maskShift, .maskAlternate]),
        ]
        let skip: Set<UInt16> = [36, 48, 49, 51, 53, 71, 76] // return, tab, space handled elsewhere; delete, esc, clear, enter
        data.withUnsafeBytes { buffer in
            guard let base = buffer.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return }
            for (modState, flags) in combos {
                for code in UInt16(0)..<UInt16(51) where !skip.contains(code) {
                    var deadKeyState: UInt32 = 0
                    var length = 0
                    var chars = [UniChar](repeating: 0, count: 8)
                    let status = UCKeyTranslate(base, code, UInt16(kUCKeyActionDown), modState, kbType,
                                                0, &deadKeyState, chars.count, &length, &chars)
                    guard status == noErr, deadKeyState == 0, length > 0 else { continue }
                    let s = String(utf16CodeUnits: chars, count: length)
                    guard s.count == 1, let ch = s.first, !ch.isNewline,
                          ch.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) }) else { continue }
                    if built[ch] == nil { built[ch] = (code, flags) }
                }
            }
        }
        // Space is always the space key.
        built[" "] = (49, [])
    }

    private static func string(_ source: TISInputSource, _ key: CFString) -> String? {
        guard let p = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String
    }
}

/// The paste path for apps that ignore Unicode events (PRD KEY-2): save every item, write the text, press ⌘V,
/// and restore the saved items only if nobody else wrote to the pasteboard in the meantime.
enum Paster {
    static let handoffDelay: TimeInterval = 0.3

    static func paste(_ text: String, pressPaste: @escaping @Sendable () -> Void) {
        DispatchQueue.main.async {
            let pb = NSPasteboard.general
            let saved: [NSPasteboardItem] = (pb.pasteboardItems ?? []).map { item in
                let copy = NSPasteboardItem()
                for type in item.types {
                    if let d = item.data(forType: type) { copy.setData(d, forType: type) }
                }
                return copy
            }
            pb.clearContents()
            pb.setString(text, forType: .string)
            let ours = pb.changeCount
            pressPaste()
            DispatchQueue.main.asyncAfter(deadline: .now() + handoffDelay) {
                guard pb.changeCount == ours else { return }
                pb.clearContents()
                if !saved.isEmpty { pb.writeObjects(saved) }
            }
        }
    }
}
