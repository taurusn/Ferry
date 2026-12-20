import Foundation

/// Ferry Host composes part of what Code shows: its refusals, an ask's eyebrow and danger, the step and tool lines,
/// state and place words. The Mac speaks English (parent PRD, M6: "messages composed on the Mac stay English"), so the
/// phone carries its own translation of every Code sentence the Mac sends, through the same String Catalog as its own
/// words (lane c4). A sentence it does not know shows as it came. Commands, paths and file names inside a sentence
/// keep their own left-to-right order.
@MainActor
enum MacWords {
    /// The phone's words for a sentence from Ferry Host.
    static func local(_ s: String) -> String {
        if s.isEmpty { return s }
        if let hit = cache[s] { return hit }
        var out = s
        if let f = exact[s] {
            out = f()
        } else {
            for p in patterns {
                let range = NSRange(s.startIndex..., in: s)
                guard let m = p.re.firstMatch(in: s, range: range) else { continue }
                let caps = (1..<m.numberOfRanges).map { i in Range(m.range(at: i), in: s).map { String(s[$0]) } ?? "" }
                out = p.make(caps)
                break
            }
        }
        if cache.count > 400 { cache = [:] }
        cache[s] = out
        return out
    }

    /// Account names: Personal and Default are words; HUMAIN and any other name stay as they are.
    static func account(_ name: String) -> String {
        switch name {
        case "Personal": String(localized: "Personal")
        case "Default": String(localized: "Default")
        default: name
        }
    }

    private static var cache: [String: String] = [:]
    private static func ltr(_ s: String) -> String { CodeWords.ltr(s) }

    private static let exact: [String: () -> String] = [
        "Could not cancel. Check the session before sending again.": { String(localized: "Could not cancel. Check the session before sending again.") },
        "Delivery is unknown. Check the session before sending again.": { String(localized: "Delivery is unknown. Check the session before sending again.") },
        "Ferry could not verify the Mac prompt. Switch away from iTerm and try again.": { String(localized: "Ferry could not verify the Mac prompt. Switch away from iTerm and try again.") },
        "Stopped before Enter. Check the Mac prompt before trying again.": { String(localized: "Stopped before Enter. Check the Mac prompt before trying again.") },
        "The photo did not attach. Check the Mac prompt before trying again.": { String(localized: "The photo did not attach. Check the Mac prompt before trying again.") },
        "The session changed during the paste. Check the Mac before trying again.": { String(localized: "The session changed during the paste. Check the Mac before trying again.") },
        "Too many pending replies. Wait for one to finish.": { String(localized: "Too many pending replies. Wait for one to finish.") },
        "Update Ferry Host to track replies.": { String(localized: "Update Ferry Host to track replies.") },
        "Answer in Codex on the Mac.": { String(localized: "Answer in Codex on the Mac.") },
        "Reply in Codex on the Mac.": { String(localized: "Reply in Codex on the Mac.") },
        "That Codex conversation is no longer available.": { String(localized: "That Codex conversation is no longer available.") },
        "Send up to 32 KB of text and four photos to Codex.": { String(localized: "Send up to 32 KB of text and four photos to Codex.") },
        "A photo is missing. Send the reply again.": { String(localized: "A photo is missing. Send the reply again.") },
        "Too many unsent photos on the Mac.": { String(localized: "Too many unsent photos on the Mac.") },
        "Send up to 32 KB of text to Codex.": { String(localized: "Send up to 32 KB of text to Codex.") },
        "Codex declined the reply. Check the session on the Mac.": { String(localized: "Codex declined the reply. Check the session on the Mac.") },
        "Check Codex on the Mac before sending again. Delivery is uncertain.": { String(localized: "Check Codex on the Mac before sending again. Delivery is uncertain.") },
        "Unlock the Mac and allow Codex replies for this phone.": { String(localized: "Unlock the Mac and allow Codex replies for this phone.") },
        "Unlock the Mac and allow Codex for this phone.": { String(localized: "Unlock the Mac and allow Codex for this phone.") },
        "Code access changed on the Mac.": { String(localized: "Code access changed on the Mac.") },
        // Refusals and failures (CommandFailure messages).
        "Already handled.": { String(localized: "Already handled.") },
        "Another phone is in control.": { String(localized: "Another phone is in control.") },
        "Claude Code was not found on this Mac.": { String(localized: "Claude Code was not found on this Mac.") },
        "Claude did not stop. Try again, or stop the session.": { String(localized: "Claude did not stop. Try again, or stop the session.") },
        "Claude was still asking something after 10 minutes, so the reply was not sent.": { String(localized: "Claude was still asking something after 10 minutes, so the reply was not sent.") },
        "The Mac locked before the reply could go, so it was not sent.": { String(localized: "The Mac locked before the reply could go, so it was not sent.") },
        // The watchdog's words (lane rest, CODE-WATCH-1, 5).
        "Claude reported progress": { String(localized: "Claude reported progress") },
        "a turn running past 3 minutes": { String(localized: "a turn running past 3 minutes") },
        "a task list of 3 or more": { String(localized: "a task list of 3 or more") },
        "by hand": { String(localized: "by hand") },
        "Quiet for 10 min": { String(localized: "Quiet for 10 min") },
        "Stopped unexpectedly": { String(localized: "Stopped unexpectedly") },
        "Stopped with an error": { String(localized: "Stopped with an error") },
        "Claude Code hit an API error": { String(localized: "Claude Code hit an API error") },
        "Paused at a usage limit": { String(localized: "Paused at a usage limit") },
        "Working memory past 80%": { String(localized: "Working memory past 80%") },
        "Steer was turned off for this phone at the Mac, so the reply was not sent.": { String(localized: "Steer was turned off for this phone at the Mac, so the reply was not sent.") },
        "Could not open the session on the Mac.": { String(localized: "Could not open the session on the Mac.") },
        "Could not open the session's terminal on the Mac.": { String(localized: "Could not open the session's terminal on the Mac.") },
        "Could not read Claude Code's sessions on the Mac.": { String(localized: "Could not read Claude Code's sessions on the Mac.") },
        "That account is not on this Mac.": { String(localized: "That account is not on this Mac.") },
        "That answer puts your own words or settings into the session, which needs Steer. Turn on Steer for this phone at the Mac.": { String(localized: "That answer puts your own words or settings into the session, which needs Steer. Turn on Steer for this phone at the Mac.") },
        "That conversation is no longer on the Mac.": { String(localized: "That conversation is no longer on the Mac.") },
        "That conversation is not on the Mac.": { String(localized: "That conversation is not on the Mac.") },
        "That folder is not on the Mac.": { String(localized: "That folder is not on the Mac.") },
        "That is too large to send to the phone.": { String(localized: "That is too large to send to the phone.") },
        "That part of the conversation is no longer there.": { String(localized: "That part of the conversation is no longer there.") },
        "That session's folder is no longer on the Mac.": { String(localized: "That session's folder is no longer on the Mac.") },
        "That terminal is closed.": { String(localized: "That terminal is closed.") },
        "The Mac is locked.": { String(localized: "The Mac is locked.") },
        "The Mac is locked. Unlock it at the Mac to do this.": { String(localized: "The Mac is locked. Unlock it at the Mac to do this.") },
        "The Mac is locked. Answers in your own words wait until it is unlocked.": { String(localized: "The Mac is locked. Answers in your own words wait until it is unlocked.") },
        "The Mac is locked. Turn on \"Also while the Mac is locked\" for this phone to answer now.": { String(localized: "The Mac is locked. Turn on \"Also while the Mac is locked\" for this phone to answer now.") },
        "The Mac did not answer.": { String(localized: "The Mac did not answer.") },
        "The connection closed.": { String(localized: "The connection closed.") },
        "Not connected to the Mac.": { String(localized: "Not connected to the Mac.") },
        "The reply did not show in the conversation. Check the session before sending it again.": { String(localized: "The reply did not show in the conversation. Check the session before sending it again.") },
        // Photos into a session (lane threads, spike S14).
        "A photo did not reach the Mac. Send it again.": { String(localized: "A photo did not reach the Mac. Send it again.") },
        "That photo has no valid name.": { String(localized: "That photo has no valid name.") },
        "That photo is too large. Ferry makes photos smaller before sending; update Ferry on the iPhone.": { String(localized: "That photo is too large. Ferry makes photos smaller before sending; update Ferry on the iPhone.") },
        "That photo could not be read as a picture.": { String(localized: "That photo could not be read as a picture.") },
        "Ferry Host could not keep the photo on the Mac.": { String(localized: "Ferry Host could not keep the photo on the Mac.") },
        "The photo did not attach in the session, so nothing was sent. Claude Code on the Mac may keep files outside the project out of this session.": { String(localized: "The photo did not attach in the session, so nothing was sent. Claude Code on the Mac may keep files outside the project out of this session.") },
        "Your words reached Claude, but the photo did not attach. Claude Code on the Mac may keep files outside the project out of this session.": { String(localized: "Your words reached Claude, but the photo did not attach. Claude Code on the Mac may keep files outside the project out of this session.") },
        "The session ended before the reply was sent.": { String(localized: "The session ended before the reply was sent.") },
        "The terminal was closed before it opened.": { String(localized: "The terminal was closed before it opened.") },
        "There is nothing to send.": { String(localized: "There is nothing to send.") },
        "This is too long to show whole on the phone, so it can only be allowed at the Mac.": { String(localized: "This is too long to show whole on the phone, so it can only be allowed at the Mac.") },
        "This phone is not allowed to do that. Change it in Ferry Host's settings.": { String(localized: "This phone is not allowed to do that. Change it in Ferry Host's settings.") },
        "This session has stopped. Resume it to open its terminal.": { String(localized: "This session has stopped. Resume it to open its terminal.") },
        "This session is not running on the Mac.": { String(localized: "This session is not running on the Mac.") },
        "This session lives in a terminal app. Type at the Mac, or bring it here.": { String(localized: "This session lives in a terminal app. Type at the Mac, or bring it here.") },
        "Try again in a moment.": { String(localized: "Try again in a moment.") },
        "Write a first prompt.": { String(localized: "Write a first prompt.") },
        // Lane new-session (CODE-ASK-7): starts that need the owner's answer to Claude Code.
        "Nothing was started.": { String(localized: "Nothing was started.") },
        "Claude Code did not finish starting within 30 seconds. Look in agent view at the Mac before you start it again.": {
            String(localized: "Claude Code did not finish starting within 30 seconds. Look in agent view at the Mac before you start it again.")
        },
        "Claude Code started the session.": { String(localized: "Claude Code started the session.") },
        "There is nothing to start.": { String(localized: "There is nothing to start.") },
        "Could not open a terminal for Claude Code on the Mac.": { String(localized: "Could not open a terminal for Claude Code on the Mac.") },
        "The start was cancelled before Claude Code's question reached the phone. Nothing was started.": {
            String(localized: "The start was cancelled before Claude Code's question reached the phone. Nothing was started.")
        },
        "Answering Claude Code on the phone needs Terminal for this phone. Turn it on at the Mac, in Ferry Host's settings under Phones.": {
            String(localized: "Answering Claude Code on the phone needs Terminal for this phone. Turn it on at the Mac, in Ferry Host's settings under Phones.")
        },
        "Claude Code wants you to accept its warning about skipping permissions first. Answer it at the Mac: Ferry Host's menu has Answer at the Mac. Or pick Auto or Ask first.": {
            String(localized: "Claude Code wants you to accept its warning about skipping permissions first. Answer it at the Mac: Ferry Host's menu has Answer at the Mac. Or pick Auto or Ask first.")
        },
        "Answered on the Mac first. Nothing was sent.": { String(localized: "Answered on the Mac first. Nothing was sent.") },
        "Claude Code blocked it when the countdown ran out. Nothing was sent.": { String(localized: "Claude Code blocked it when the countdown ran out. Nothing was sent.") },
        "This is no longer waiting. Nothing was sent.": { String(localized: "This is no longer waiting. Nothing was sent.") },
        "Claude Code could not start the session.": { String(localized: "Claude Code could not start the session.") },
        "Claude Code could not stop this session.": { String(localized: "Claude Code could not stop this session.") },
        "Claude Code could not remove this session.": { String(localized: "Claude Code could not remove this session.") },
        "Not running · a reply starts it again": { String(localized: "Not running · a reply starts it again") },
        // The state of Claude Code on the Mac (CodeStatus messages).
        "Claude Code is off for this phone. Turn it on in Ferry Host's settings.": { String(localized: "Claude Code is off for this phone. Turn it on in Ferry Host's settings.") },
        "Connect Claude Code in Ferry Host's settings on the Mac.": { String(localized: "Connect Claude Code in Ferry Host's settings on the Mac.") },
        "Ferry's hook helper is missing. Connect again in Ferry Host's settings.": { String(localized: "Ferry's hook helper is missing. Connect again in Ferry Host's settings.") },
        "A policy on this Mac lets only managed hooks run. Sessions can be seen but not answered from the phone.": { String(localized: "A policy on this Mac lets only managed hooks run. Sessions can be seen but not answered from the phone.") },
        // The terminal's end.
        "Terminal was turned off for this phone at the Mac. The session keeps running.": { String(localized: "Terminal was turned off for this phone at the Mac. The session keeps running.") },
        "The Mac locked, so the terminal closed. The session keeps running.": { String(localized: "The Mac locked, so the terminal closed. The session keeps running.") },
        "The terminal closed on the Mac. The session keeps running unless it was stopped.": { String(localized: "The terminal closed on the Mac. The session keeps running unless it was stopped.") },
        // Notes in a conversation.
        "Conversation compacted": { String(localized: "Conversation compacted") },
        "Claude Code could not reach the API and is retrying": { String(localized: "Claude Code could not reach the API and is retrying") },
        // What an ask is (the card's eyebrow) and why it still asks.
        "Claude wants to remove files": { String(localized: "Claude wants to remove files") },
        "Claude wants to run a command": { String(localized: "Claude wants to run a command") },
        "Claude wants to edit a file": { String(localized: "Claude wants to edit a file") },
        "Claude wants to write a file": { String(localized: "Claude wants to write a file") },
        "Claude wants to open a web page": { String(localized: "Claude wants to open a web page") },
        "Claude wants to search the web": { String(localized: "Claude wants to search the web") },
        "Claude is asking": { String(localized: "Claude is asking") },
        "Claude has a plan": { String(localized: "Claude has a plan") },
        "Rewrites history on the remote": { String(localized: "Rewrites history on the remote") },
        "Removes from the root of the disk": { String(localized: "Removes from the root of the disk") },
        "Removes your home folder": { String(localized: "Removes your home folder") },
        "Removes the working folder or the folder above it": { String(localized: "Removes the working folder or the folder above it") },
        "A folder named by a shell variable: if it is empty, this removes from the root": { String(localized: "A folder named by a shell variable: if it is empty, this removes from the root") },
        "Removes a folder at the top of your home folder": { String(localized: "Removes a folder at the top of your home folder") },
        "Removes a folder that holds the working folder": { String(localized: "Removes a folder that holds the working folder") },
        // Where a session runs, and what it is doing or waiting for.
        "Background": { String(localized: "Background") },
        "A terminal": { String(localized: "A terminal") },
        "Finished": { String(localized: "Finished") },
        "Stopped": { String(localized: "Stopped") },
        "Turn finished · at its prompt": { String(localized: "Turn finished · at its prompt") },
        "permission prompt": { String(localized: "At a permission prompt") },
        "input needed": { String(localized: "Needs your input") },
        "sandbox request": { String(localized: "At a sandbox request") },
        "worker request": { String(localized: "At a worker request") },
        "dialog open": { String(localized: "A dialog is open") },
        "Editing a file": { String(localized: "Editing a file") },
        "Writing a file": { String(localized: "Writing a file") },
        "Reading a file": { String(localized: "Reading a file") },
        "Searching": { String(localized: "Searching") },
        "Reading a web page": { String(localized: "Reading a web page") },
        "Searching the web": { String(localized: "Searching the web") },
        "Running a subagent": { String(localized: "Running a subagent") },
        "Asking you a question": { String(localized: "Asking you a question") },
        "Presenting a plan": { String(localized: "Presenting a plan") },
        "Using a tool": { String(localized: "Using a tool") },
        "Ran a subagent": { String(localized: "Ran a subagent") },
        "Asked you a question": { String(localized: "Asked you a question") },
        "Presented a plan": { String(localized: "Presented a plan") },
        "Entered plan mode": { String(localized: "Entered plan mode") },
        "Updated the task list": { String(localized: "Updated the task list") },
        // Lane tty (CODE-TTY-10): a session living in iTerm.
        "Claude was still working after 10 minutes, so the reply was not sent.": { String(localized: "Claude was still working after 10 minutes, so the reply was not sent.") },
        "Claude is working. Change the mode when the turn ends.": { String(localized: "Claude is working. Change the mode when the turn ends.") },
        "Waiting: someone is typing in that window at the Mac.": { String(localized: "Waiting: someone is typing in that window at the Mac.") },
        "Someone kept typing in that window at the Mac, so the reply was not sent.": { String(localized: "Someone kept typing in that window at the Mac, so the reply was not sent.") },
        "You left words in Claude's prompt at the Mac.": { String(localized: "You left words in Claude's prompt at the Mac.") },
        "Your words stayed in Claude's prompt at the Mac, so the reply was not sent.": { String(localized: "Your words stayed in Claude's prompt at the Mac, so the reply was not sent.") },
        "Claude was still asking something after 2 minutes, so the reply was not sent.": { String(localized: "Claude was still asking something after 2 minutes, so the reply was not sent.") },
        "Ferry can't see Claude's prompt in that iTerm window. Bring here or Type at the Mac.": { String(localized: "Ferry can't see Claude's prompt in that iTerm window. Bring here or Type at the Mac.") },
        "An editor is open in that window. Close it at the Mac, then try again.": { String(localized: "An editor is open in that window. Close it at the Mac, then try again.") },
        "A menu is open in that window. Close it at the Mac, then try again.": { String(localized: "A menu is open in that window. Close it at the Mac, then try again.") },
        "A history search is open in that window. Close it at the Mac, then try again.": { String(localized: "A history search is open in that window. Close it at the Mac, then try again.") },
        "The transcript view is open in that window. Close it at the Mac, then try again.": { String(localized: "The transcript view is open in that window. Close it at the Mac, then try again.") },
        "Claude has exited in that window.": { String(localized: "Claude has exited in that window.") },
        "Claude is suspended in that window (Ctrl+Z).": { String(localized: "Claude is suspended in that window (Ctrl+Z).") },
        "Something else is running in front of Claude in that window.": { String(localized: "Something else is running in front of Claude in that window.") },
        "This conversation is open in two windows.": { String(localized: "This conversation is open in two windows.") },
        "iTerm did not answer.": { String(localized: "iTerm did not answer.") },
        "iTerm isn't running.": { String(localized: "iTerm isn't running.") },
        "Allow Ferry Host to control iTerm at the Mac.": { String(localized: "Allow Ferry Host to control iTerm at the Mac.") },
        "Typing is off for this account: Claude Code uses vim keys in it. Type at the Mac.": { String(localized: "Typing is off for this account: Claude Code uses vim keys in it. Type at the Mac.") },
        "Opens a menu in iTerm. Type at the Mac to use it.": { String(localized: "Opens a menu in iTerm. Type at the Mac to use it.") },
        "A session in iTerm keeps its model and effort. Bring it here to change them.": { String(localized: "A session in iTerm keeps its model and effort. Bring it here to change them.") },
        "Claude's prompt changed while Ferry typed, so nothing was sent.": { String(localized: "Claude's prompt changed while Ferry typed, so nothing was sent.") },
        "Claude's prompt changed while Ferry checked it, so nothing was sent. Ferry typed one x there, which may still be in the prompt. Check it at the Mac.": { String(localized: "Claude's prompt changed while Ferry checked it, so nothing was sent. Ferry typed one x there, which may still be in the prompt. Check it at the Mac.") },
        "Claude is working. Bring here when it finishes, or Interrupt first.": { String(localized: "Claude is working. Bring here when it finishes, or Interrupt first.") },
        "Background work is still running in that session. Bring it here once that ends.": { String(localized: "Background work is still running in that session. Bring it here once that ends.") },
        "Claude is asking something in that window. Answer it first, then bring the session here.": { String(localized: "Claude is asking something in that window. Answer it first, then bring the session here.") },
        "Ferry does not end a session in an iTerm window. Type at the Mac to do it there.": { String(localized: "Ferry does not end a session in an iTerm window. Type at the Mac to do it there.") },
        "Use Bring here in the session's menu to move it to the background.": { String(localized: "Use Bring here in the session's menu to move it to the background.") },
        "Interrupted, so this reply was not sent.": { String(localized: "Interrupted, so this reply was not sent.") },
        "Claude did not stop. Try again.": { String(localized: "Claude did not stop. Try again.") },
        "Let Ferry Host control iTerm at the Mac (System Settings, Privacy & Security, Automation), then try again.": { String(localized: "Let Ferry Host control iTerm at the Mac (System Settings, Privacy & Security, Automation), then try again.") },
        "That iTerm window is gone.": { String(localized: "That iTerm window is gone.") },
        "Something else is in Claude's prompt at the Mac, so Ferry did not press Enter. Check it there.": { String(localized: "Something else is in Claude's prompt at the Mac, so Ferry did not press Enter. Check it there.") },
        "Ferry could not take its words back out of Claude's prompt at the Mac. Check it there.": { String(localized: "Ferry could not take its words back out of Claude's prompt at the Mac. Check it there.") },
        "Cancelled. Nothing was typed at the Mac.": { String(localized: "Cancelled. Nothing was typed at the Mac.") },
        "Your prompt is back in Claude's box at the Mac.": { String(localized: "Your prompt is back in Claude's box at the Mac.") },
        "This session does not live in iTerm.": { String(localized: "This session does not live in iTerm.") },
        "The Mac is locked. Unlock it to reply.": { String(localized: "The Mac is locked. Unlock it to reply.") },
        // Broadcast Input (review F7).
        "Broadcast Input is on in that iTerm window, so Ferry didn't type.": { String(localized: "Broadcast Input is on in that iTerm window, so Ferry didn't type.") },
        "Broadcast Input is on in that iTerm window, so Ferry didn't press Enter, and its words may still be in the window's other panes.": { String(localized: "Broadcast Input is on in that iTerm window, so Ferry didn't press Enter, and its words may still be in the window's other panes.") },
    ]

    private struct Pattern {
        let re: NSRegularExpression
        let make: ([String]) -> String
    }

    /// `%@` stands for one part that varies; the first template that matches wins, so longer ones come first.
    private static func p(_ template: String, _ make: @escaping ([String]) -> String) -> Pattern {
        let body = NSRegularExpression.escapedPattern(for: template).replacingOccurrences(of: "%@", with: "(.+?)")
        // Every template is a fixed literal, so the expression always compiles.
        return Pattern(re: try! NSRegularExpression(pattern: "^" + body + "$", options: [.dotMatchesLineSeparators]), make: make)
    }

    private static let patterns: [Pattern] = [
        p("Not sent: %@") { c in String(localized: "Not sent: \(local(c[0]))") },
        p("Send at most %@ photos with one reply.") { c in String(localized: "Send at most \(c[0]) photos with one reply.") },
        p("Answered on %@ first. Nothing was sent.") { c in String(localized: "Answered on \(c[0]) first. Nothing was sent.") },
        p("%@ is for reading and answering only. Start sessions in another account.") { c in String(localized: "\(account(c[0])) is for reading and answering only. Start sessions in another account.") },
        p("This session lives in %@. Type at the Mac, or bring it here.") { c in String(localized: "This session lives in \(c[0]). Type at the Mac, or bring it here.") },
        p("The session started (%@) but did not show in Claude Code's list.") { c in String(localized: "The session started (\(ltr(c[0]))) but did not show in Claude Code's list.") },
        // Lane new-session (ClaudeStart.sentence): Claude Code's reason and where to answer it. Its own words stay as
        // they came, in their own direction.
        p("%@ has not trusted this folder yet, so Claude Code asks you first. Answer it at the Mac: Ferry Host's menu has Answer at the Mac.") { c in
            String(localized: "\(account(c[0])) has not trusted this folder yet, so Claude Code asks you first. Answer it at the Mac: Ferry Host's menu has Answer at the Mac.")
        },
        p("Claude Code asks about the home folder at every start, so %@ needs your answer first. Answer it at the Mac: Ferry Host's menu has Answer at the Mac.") { c in
            String(localized: "Claude Code asks about the home folder at every start, so \(account(c[0])) needs your answer first. Answer it at the Mac: Ferry Host's menu has Answer at the Mac.")
        },
        p("Claude Code did not start the session. It said: %@") { c in String(localized: "Claude Code did not start the session. It said: \(ltr(c[0]))") },
        p("Claude Code ended (exit %@) without starting the session and gave no reason.") { c in
            String(localized: "Claude Code ended (exit \(ltr(c[0]))) without starting the session and gave no reason.")
        },
        p("%@ is no longer on the Mac. Pick another folder.") { c in String(localized: "\(ltr(c[0])) is no longer on the Mac. Pick another folder.") },
        p("%@ has not trusted this folder: Claude Code trusts the home folder one session at a time, so a session started from the phone needs a project folder.") { c in
            String(localized: "\(account(c[0])) has not trusted this folder: Claude Code trusts the home folder one session at a time, so a session started from the phone needs a project folder.")
        },
        p("%@ has not trusted this folder yet. Run claude there once at the Mac and accept its trust prompt.") { c in
            String(localized: "\(account(c[0])) has not trusted this folder yet. Run claude there once at the Mac and accept its trust prompt.")
        },
        p("Claude Code %@ is older than Ferry supports. Update it on the Mac.") { c in String(localized: "Claude Code \(ltr(c[0])) is older than Ferry supports. Update it on the Mac.") },
        p("Claude wants to use %@: %@") { c in String(localized: "Claude wants to use \(ltr(c[0])): \(ltr(c[1]))") },
        p("Claude wants to use %@") { c in String(localized: "Claude wants to use \(ltr(c[0]))") },
        p("Always allow access to %@ for the rest of this session") { c in String(localized: "Always allow access to \(ltr(c[0])) for the rest of this session") },
        p("Always allow access to %@") { c in String(localized: "Always allow access to \(ltr(c[0]))") },
        p("Always allow %@ in this project, on this Mac") { c in String(localized: "Always allow \(ltr(c[0])) in this project, on this Mac") },
        p("Always allow %@ in this project") { c in String(localized: "Always allow \(ltr(c[0])) in this project") },
        p("Always allow %@ for this session") { c in String(localized: "Always allow \(ltr(c[0])) for this session") },
        p("Always allow %@ everywhere") { c in String(localized: "Always allow \(ltr(c[0])) everywhere") },
        p("Running %@") { c in String(localized: "Running \(ltr(c[0]))") },
        p("Editing %@") { c in String(localized: "Editing \(ltr(c[0]))") },
        p("Writing %@") { c in String(localized: "Writing \(ltr(c[0]))") },
        p("Reading %@") { c in String(localized: "Reading \(ltr(c[0]))") },
        p("Using %@") { c in String(localized: "Using \(ltr(c[0]))") },
        p("Ran a subagent: %@") { c in String(localized: "Ran a subagent: \(c[0])") },
        p("Ran %@") { c in String(localized: "Ran \(ltr(c[0]))") },
        p("Edited %@") { c in String(localized: "Edited \(ltr(c[0]))") },
        p("Wrote %@") { c in String(localized: "Wrote \(ltr(c[0]))") },
        p("Read %@") { c in String(localized: "Read \(ltr(c[0]))") },
        p("Searched the web for %@") { c in String(localized: "Searched the web for \(ltr(c[0]))") },
        p("Searched for %@") { c in String(localized: "Searched for \(ltr(c[0]))") },
        p("Used the %@ skill") { c in String(localized: "Used the \(ltr(c[0])) skill") },
        p("Used %@: %@") { c in String(localized: "Used \(ltr(c[0])): \(ltr(c[1]))") },
        p("Used %@") { c in String(localized: "Used \(ltr(c[0]))") },
    ]
}
