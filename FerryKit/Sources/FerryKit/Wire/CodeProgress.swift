import Foundation

// Ferry Code, lane rest (PRD-code 6.12, 6.13): where the work is, without asking, and the watchdog for long work.
// Push delivery (CODE-WATCH-4, CODE-PROG-12) waits on the owner's APNs key; this is what the Noise link carries.

/// The feature a Mac lists when it reports progress and runs the watchdog; a phone sends `codeWatchSession` only then.
public let codeProgressFeature = "codeProgress"

/// One step Claude reported finished, with when (the status table's Steps, CODE-PROG-7).
public struct CodeStep: Codable, Sendable, Equatable, Hashable {
    public var name: String
    public var at: Date
    public init(name: String, at: Date) { self.name = name; self.at = at }
}

/// Where a session's work is (CODE-PROG-1 to 6). Every number says where it comes from: Claude's own report
/// (`report_progress`), the task tools, or the transcript.
public struct CodeProgress: Codable, Sendable, Equatable {
    // Claude's count, from Ferry's `report_progress` tool (CODE-PROG-6, spike S12).
    public var step: String?
    public var done: Int?
    public var total: Int?
    public var nextVisible: String?
    public var estimate: String?
    public var reportedAt: Date?
    /// Steps Claude added at its latest report ("+2 steps", shown once; the count never shrinks without it).
    public var added: Int?
    /// Steps reported finished, oldest first (at most 30).
    public var steps: [CodeStep]
    // The task tools, where a session has them (TaskCreated, TaskCompleted hooks).
    public var tasksDone: Int?
    public var tasksTotal: Int?
    // The transcript (CODE-PROG-4, 5).
    /// The transcript's last write: "Active 20 s ago".
    public var lastActivity: Date?
    /// The context the last request used, and the model's window when Ferry knows it (else no percentage).
    public var contextTokens: Int?
    public var contextWindow: Int?
    /// When the current turn started working, for "running 41 min".
    public var workingSince: Date?
    // The watchdog (CODE-WATCH-1 to 9).
    public var watching: Bool
    /// Why it watches: "long turn", "Claude reported progress", "by hand".
    public var watchReason: String?
    /// One line when something needs saying ("Quiet for 10 min", "Stopped unexpectedly"); `alarm` marks the rust ones.
    public var notice: String?
    public var alarm: Bool
    /// The Mac is held awake for this work (on power only, CODE-WATCH-6).
    public var keepingAwake: Bool

    public init(step: String? = nil, done: Int? = nil, total: Int? = nil, nextVisible: String? = nil, estimate: String? = nil,
                reportedAt: Date? = nil, added: Int? = nil, steps: [CodeStep] = [], tasksDone: Int? = nil, tasksTotal: Int? = nil,
                lastActivity: Date? = nil, contextTokens: Int? = nil, contextWindow: Int? = nil, workingSince: Date? = nil,
                watching: Bool = false, watchReason: String? = nil, notice: String? = nil, alarm: Bool = false, keepingAwake: Bool = false) {
        self.step = step; self.done = done; self.total = total; self.nextVisible = nextVisible; self.estimate = estimate
        self.reportedAt = reportedAt; self.added = added; self.steps = steps; self.tasksDone = tasksDone; self.tasksTotal = tasksTotal
        self.lastActivity = lastActivity; self.contextTokens = contextTokens; self.contextWindow = contextWindow
        self.workingSince = workingSince; self.watching = watching; self.watchReason = watchReason; self.notice = notice
        self.alarm = alarm; self.keepingAwake = keepingAwake
    }

    /// Steps done over steps, from Claude's count first, then the task tools; nil when nothing honest counts
    /// (CODE-PROG-1: never a percentage made up from time).
    public var counted: (done: Int, total: Int)? {
        if let d = done, let t = total, t > 0 { return (min(d, t), t) }
        if let d = tasksDone, let t = tasksTotal, t > 0 { return (min(d, t), t) }
        return nil
    }

    /// The share of the context window used, when the window is known (CODE-PROG-5).
    public var contextShare: Double? {
        guard let used = contextTokens, let w = contextWindow, w > 0 else { return nil }
        return Double(used) / Double(w)
    }
}
