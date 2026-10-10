// probectl: sends a command to a running Ferry Probe and waits for its acknowledgement in the log.
//
//   swift FerryProbe/probectl.swift focus:text
//   swift FerryProbe/probectl.swift clear
//   swift FerryProbe/probectl.swift --no-wait quit
//   swift FerryProbe/probectl.swift --timeout 5 activate
//
// Commands: focus:text focus:web-input focus:web-textarea focus:web-editable focus:keys
//           focus:clicks clear activate layout ping quit
// The command goes out as a distributed notification named com.hatim.ferry.probe.command,
// with the command as the object string and as userInfo["command"], plus userInfo["id"].
// Exit status: 0 acknowledged (ok true), 1 refused (ok false), 2 usage, 3 no acknowledgement in time.
import Foundation

let name = Notification.Name("com.hatim.ferry.probe.command")
let known = ["focus:text", "focus:web-input", "focus:web-textarea", "focus:web-editable", "focus:keys",
             "focus:clicks", "clear", "activate", "layout", "ping", "quit"]

var args = Array(CommandLine.arguments.dropFirst())
var wait = true
var timeout = 4.0
var command: String?
while !args.isEmpty {
    let a = args.removeFirst()
    switch a {
    case "--no-wait": wait = false
    case "--timeout":
        guard let v = args.first.flatMap(Double.init) else { fputs("--timeout needs seconds\n", stderr); exit(2) }
        timeout = v
        args.removeFirst()
    case "-h", "--help":
        print("usage: swift probectl.swift [--no-wait] [--timeout s] <\(known.joined(separator: "|"))>")
        exit(0)
    default: command = a
    }
}
guard let command else {
    fputs("usage: swift probectl.swift [--no-wait] [--timeout s] <\(known.joined(separator: "|"))>\n", stderr)
    exit(2)
}
if !known.contains(command) { fputs("warning: \(command) is not a known command; sending anyway\n", stderr) }

// Log next to the app: <repo>/build/logs/probe.jsonl, found from this script's location.
let script = URL(fileURLWithPath: #filePath, relativeTo: URL(fileURLWithPath: FileManager.default.currentDirectoryPath))
let logURL = script.deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("build/logs/probe.jsonl").standardizedFileURL

let id = UUID().uuidString
DistributedNotificationCenter.default().postNotificationName(
    name, object: command, userInfo: ["command": command, "id": id], deliverImmediately: true)

if !wait {
    print("{\"sent\":\"\(command)\",\"id\":\"\(id)\"}")
    exit(0)
}

// The acknowledgement is the app "command" line carrying this id ("cleared" for clear, which
// truncates the log after acknowledging).
let deadline = Date().addingTimeInterval(timeout)
while Date() < deadline {
    if let text = try? String(contentsOf: logURL, encoding: .utf8) {
        for line in text.split(separator: "\n") where line.contains("\"id\":\"\(id)\"") {
            guard let obj = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  let type = obj["type"] as? String else { continue }
            if type == "command" && command != "clear" {
                print(line)
                exit((obj["ok"] as? Bool) == true ? 0 : 1)
            }
            if type == "cleared" {
                print(line)
                exit(0)
            }
        }
    }
    RunLoop.current.run(until: Date().addingTimeInterval(0.05))
}
fputs("no acknowledgement for \(command) (id \(id)) within \(timeout)s in \(logURL.path); is Ferry Probe running?\n", stderr)
exit(3)
