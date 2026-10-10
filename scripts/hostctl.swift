// Posts a test-hook command to a Debug Ferry Host started with FERRY_TEST_HOOKS=1.
// Usage: swift scripts/hostctl.swift pair|allow-all|allow-default|decline|pause|stop
import Foundation
let command = CommandLine.arguments.dropFirst().first ?? ""
DistributedNotificationCenter.default().postNotificationName(.init("com.hatim.ferry.host.test"), object: command, userInfo: nil, deliverImmediately: true)
RunLoop.current.run(until: Date().addingTimeInterval(0.3))
print("posted \(command)")
