// Lane push, risk 11: a push sent with the real APNs key but sealed by someone who is not the Mac (a forger with a
// fresh key, so the box cannot open). It even names an action category in the clear. Prints only status and reason.
// Usage: swift fakepush.swift "<phone name>"
import Foundation
import CryptoKit
let phoneName = CommandLine.arguments.dropFirst().first ?? "iPhone 17 Pro"
let support = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Ferry Host")
let phones = try! JSONSerialization.jsonObject(with: Data(contentsOf: support.appendingPathComponent("phones.json"))) as! [[String: Any]]
guard let phone = phones.first(where: { $0["name"] as? String == phoneName && $0["push"] != nil }), let push = phone["push"] as? [String: Any],
      let token = (push["token"] as? String).flatMap({ Data(base64Encoded: $0) }) else { print("no push registration for \(phoneName)"); exit(1) }
let sandbox = push["sandbox"] as? Bool ?? true
let folder = support.appendingPathComponent("apns")
let name = try! FileManager.default.contentsOfDirectory(atPath: folder.path).first { $0.hasPrefix("AuthKey_") && $0.hasSuffix(".p8") }!
let kid = String(name.dropFirst(8).dropLast(3))
let key = try! P256.Signing.PrivateKey(pemRepresentation: String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8))
func b64(_ d: Data) -> String { d.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "") }
let h = b64(try! JSONSerialization.data(withJSONObject: ["alg": "ES256", "kid": kid], options: [.sortedKeys]))
let c = b64(try! JSONSerialization.data(withJSONObject: ["iss": "2U8YZJV343", "iat": Int(Date().timeIntervalSince1970)], options: [.sortedKeys]))
let jwt = "\(h).\(c).\(b64(try! key.signature(for: Data("\(h).\(c)".utf8)).rawRepresentation))"
let hostID = UserDefaults(suiteName: "com.hatim.ferry.host")?.string(forKey: "hostID") ?? "unknown"
// A forger's box: a fresh key and a ChaChaPoly box under a key the phone cannot derive.
let forged = try! ChaChaPoly.seal(Data(#"{"askID":"x"}"#.utf8), using: SymmetricKey(size: .bits256)).combined
let body: [String: Any] = [
    "aps": ["alert": ["title": "Claude Code", "body": "A session on your Mac needs you."], "mutable-content": 1, "category": "code.approval.allow"],
    "f": ["v": 1, "h": hostID, "e": Curve25519.KeyAgreement.PrivateKey().publicKey.rawRepresentation.base64EncodedString(), "b": forged.base64EncodedString()],
]
let hex = token.map { String(format: "%02x", $0) }.joined()
var req = URLRequest(url: URL(string: "https://\(sandbox ? "api.sandbox" : "api").push.apple.com/3/device/\(hex)")!)
req.httpMethod = "POST"
req.httpBody = try! JSONSerialization.data(withJSONObject: body)
req.setValue("bearer \(jwt)", forHTTPHeaderField: "authorization")
req.setValue("com.hatim.ferry", forHTTPHeaderField: "apns-topic")
req.setValue("alert", forHTTPHeaderField: "apns-push-type")
let sem = DispatchSemaphore(value: 0)
URLSession.shared.dataTask(with: req) { d, r, e in
    print("fake push to \(phoneName): status=\((r as? HTTPURLResponse)?.statusCode ?? 0) body=\(d.map { String(decoding: $0, as: UTF8.self) } ?? "-")")
    sem.signal()
}.resume()
sem.wait()
