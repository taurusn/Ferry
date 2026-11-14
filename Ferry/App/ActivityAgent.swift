import ActivityKit
import UIKit
import FerryKit

/// Lane push, step 3 (PRD-code CODE-ISL-1 to 6, CODE-PROG-12): the Live Activity "Claude Code on <Mac>".
/// Started while Ferry is open and something is working or waiting (so its push token reaches the Mac over the live
/// link; the system shows it once Ferry leaves the screen); updated from each snapshot while Ferry runs and by the
/// Mac's priority 5 pushes otherwise; ended by the Mac after 10 quiet minutes. Its content is counts unless the owner
/// chose Words for an account at the Mac; the phone's own updates always use counts (CODE-ISL-6).
@MainActor
final class ActivityAgent {
    static let shared = ActivityAgent()
    private var tokenTasks: [String: Task<Void, Never>] = [:]
    private var lastLocal: [String: CodeActivityState] = [:]

    /// Activities for a Mac that are still on screen. A stale one counts: it only missed the Mac's updates for a
    /// minute, and treating it as gone started a second activity beside it (2026-11-11 19:00 and 19:30).
    private nonisolated static func live(_ host: String) -> [Activity<CodeActivityAttributes>] {
        Activity<CodeActivityAttributes>.activities
            .filter { $0.attributes.hostID == host && ($0.activityState == .active || $0.activityState == .stale) }
            .sorted { $0.content.state.heard > $1.content.state.heard }
    }

    private func current(_ host: String) -> Activity<CodeActivityAttributes>? { Self.live(host).first }

    /// One activity per Mac (the Mac updates only one per phone): the freshest stays, every other one ends now, and
    /// the Mac gets the kept one's token again in case an extra one's registration replaced it there.
    private func keepOne(_ host: String, connection c: MacConnection) {
        let all = Self.live(host)
        guard all.count > 1, let keep = all.first else { return }
        for extra in all.dropFirst() {
            let id = extra.id
            Task { await Self.end(id: id) }
        }
        ConnectionLog.write("activity extras ended count=\(all.count - 1)")
        if let token = keep.pushToken {
            #if DEBUG
            let sandbox = true
            #else
            let sandbox = false
            #endif
            let r = CodeActivityRegistration(token: token, activityID: keep.id, sandbox: sandbox, topic: Bundle.main.bundleIdentifier ?? "com.hatim.ferry")
            Task { await Self.register(r, host: host) }
        }
        watchToken(keep, connection: c)
    }

    /// Each snapshot from a Mac that pushes (`codePushFeature`) to a phone with the Answer grant.
    func snapshot(_ snap: CodeSnapshot, from c: MacConnection) {
        guard c.supportsCode, c.welcome?.features?.contains(codePushFeature) == true, c.permissions.contains(.codeAnswer) else { return }
        let host = c.mac.hostID
        let names = Dictionary(snap.status.accounts.map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a })
        // The phone's own updates never leave it: titles in the clear, for the accounts the owner lets show them.
        let titles = Set(snap.status.accounts.filter { $0.lockTitles == true }.map(\.id))
        let state = CodeActivityState.from(snap, accountName: { names[$0] ?? $0 }, words: { titles.contains($0) })
        keepOne(host, connection: c)
        if let a = current(host) {
            var same = lastLocal[host]
            same?.heard = state.heard
            guard same != state else { return }
            lastLocal[host] = state
            Task { await Self.update(host: host, state) }
            watchToken(a, connection: c)
            return
        }
        guard state.busy, UIApplication.shared.applicationState == .active, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        do {
            let a = try Activity.request(attributes: CodeActivityAttributes(hostID: host, hostName: c.mac.name),
                                         content: ActivityContent(state: state, staleDate: Date().addingTimeInterval(60)),
                                         pushType: .token)
            lastLocal[host] = state
            ConnectionLog.write("activity started waiting=\(state.waiting) working=\(state.working)")
            watchToken(a, connection: c)
        } catch {
            ConnectionLog.write("activity not started \((error as NSError).code)")
        }
    }

    /// Updates by looking the activity up again: an `Activity` cannot cross into the update call (Swift 6).
    /// Ends one activity by its ID, looked up again for the same reason as `update`.
    private nonisolated static func end(id: String) async {
        guard let a = Activity<CodeActivityAttributes>.activities.first(where: { $0.id == id }) else { return }
        await a.end(nil, dismissalPolicy: .immediate)
    }

    private nonisolated static func update(host: String, _ state: CodeActivityState) async {
        guard let a = live(host).first else { return }
        await a.update(ActivityContent(state: state, staleDate: Date().addingTimeInterval(60)))
    }

    /// Sends the activity's push token to the Mac each time it changes, and its end when it ends.
    private func watchToken(_ a: Activity<CodeActivityAttributes>, connection c: MacConnection) {
        guard tokenTasks[a.id] == nil else { return }
        let host = c.mac.hostID, id = a.id
        #if DEBUG
        let sandbox = true
        #else
        let sandbox = false
        #endif
        let topic = Bundle.main.bundleIdentifier ?? "com.hatim.ferry"
        tokenTasks[id] = Task { [weak self] in
            Task {
                for await state in a.activityStateUpdates where state == .ended || state == .dismissed {
                    await Self.register(CodeActivityRegistration(token: nil, activityID: id, sandbox: sandbox, topic: topic), host: host)
                    self?.tokenTasks[id]?.cancel()
                    self?.tokenTasks[id] = nil
                    self?.lastLocal[host] = nil
                    break
                }
            }
            for await token in a.pushTokenUpdates {
                ConnectionLog.write("activity token \(token.count) bytes")
                await Self.register(CodeActivityRegistration(token: token, activityID: id, sandbox: sandbox, topic: topic), host: host)
            }
        }
    }

    /// Over the live link when there is one, else a one-shot connection (the system gives the app time for a new token).
    private static func register(_ r: CodeActivityRegistration, host: String) async {
        do {
            if let c = AppModel.shared.connection, c.mac.hostID == host, c.isLive {
                _ = try await c.run(.codeActivityRegister(r))
            } else {
                _ = try await OneShot.run(.codeActivityRegister(r), hostID: host, limit: 8)
            }
            ConnectionLog.write("activity \(r.token == nil ? "end" : "token") sent")
        } catch {
            ConnectionLog.write("activity register failed \(error)")
        }
    }
}
