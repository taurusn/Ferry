import ActivityKit
import FerryKit

/// Lane push, step 3 (PRD-code CODE-ISL-1): "Claude Code on <Mac>". One activity per Mac; its content is
/// `CodeActivityState`, updated by the app while it runs and by the Mac's ActivityKit pushes (CODE-PROG-12).
struct CodeActivityAttributes: ActivityAttributes {
    typealias ContentState = CodeActivityState
    var hostID: String
    var hostName: String
}
