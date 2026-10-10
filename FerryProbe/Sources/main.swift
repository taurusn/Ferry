import AppKit

// Ferry Probe: an independent witness for input that reaches a real Mac app.
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
