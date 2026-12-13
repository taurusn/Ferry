import Foundation
import CryptoKit

/// Short-lived WebSocket to the existing local Codex daemon. A new stdio server
/// would have a different set of loaded threads. No listening port or shell.
final class CodexSocket {
    typealias Object = [String: Any]
    enum Failure: Error { case offline, invalid, rejected }
    private let fd: Int32
    private var nextID = 0
    private var deadline = ProcessInfo.processInfo.systemUptime + 4
    private var buffer = Data()

    init(path: String) throws {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let length = MemoryLayout<sockaddr_un>.size
        address.sun_len = UInt8(length)
        let bytes = Array(path.utf8CString)
        guard bytes.count <= MemoryLayout.size(ofValue: address.sun_path) else { throw Failure.invalid }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes.map { UInt8(bitPattern: $0) }) }
        let socketFD = socket(AF_UNIX, SOCK_STREAM, 0)
        guard socketFD >= 0 else { throw Failure.offline }
        fd = socketFD
        var one: Int32 = 1
        var timeout = timeval(tv_sec: 2, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout.size(ofValue: one)))
        for option in [SO_RCVTIMEO, SO_SNDTIMEO] {
            setsockopt(fd, SOL_SOCKET, option, &timeout, socklen_t(MemoryLayout.size(ofValue: timeout)))
        }
        let result = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.connect(socketFD, $0, socklen_t(length)) }
        }
        var uid: uid_t = 0, gid: gid_t = 0
        guard result == 0, getpeereid(fd, &uid, &gid) == 0, uid == geteuid() else { throw Failure.offline }
        let key = Self.random(16).base64EncodedString()
        let request = "GET / HTTP/1.1\r\nHost: localhost\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: \(key)\r\nSec-WebSocket-Version: 13\r\n\r\n"
        try writeAll(Data(request.utf8))
        var header = Data()
        while !header.suffix(4).elementsEqual([13, 10, 13, 10]) {
            guard header.count < 8192 else { throw Failure.invalid }
            header.append(try take(1))
        }
        let accept = Data(Insecure.SHA1.hash(data: Data((key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").utf8))).base64EncodedString()
        let lines = String(decoding: header, as: UTF8.self).components(separatedBy: "\r\n")
        guard lines.first?.hasPrefix("HTTP/1.1 101 ") == true,
              lines.contains(where: { $0.lowercased().hasPrefix("sec-websocket-accept:") && $0.hasSuffix(accept) }) else { throw Failure.invalid }
        _ = try call("initialize", ["clientInfo": ["name": "ferry_host", "version": "1.0"]])
        try send(["method": "initialized"])
    }

    deinit { close(fd) }

    func call(_ method: String, _ params: Object = [:]) throws -> Object {
        nextID += 1
        try send(["method": method, "id": nextID, "params": params])
        for _ in 0..<128 {
            let message = try receive()
            guard let response = try JSONSerialization.jsonObject(with: message) as? Object,
                  response["method"] == nil, response["id"] as? Int == nextID else { continue }
            if response["error"] != nil { throw Failure.rejected }
            guard let result = response["result"] as? Object else { throw Failure.invalid }
            return result
        }
        throw Failure.invalid
    }

    private static func random(_ count: Int) -> Data {
        Data((0..<count).map { _ in UInt8.random(in: 0...255) })
    }

    private func writeAll(_ data: Data) throws {
        try data.withUnsafeBytes { bytes in
            var offset = 0
            while offset < bytes.count {
                guard ProcessInfo.processInfo.systemUptime < deadline else { throw Failure.offline }
                let n = Darwin.write(fd, bytes.baseAddress!.advanced(by: offset), bytes.count - offset)
                if n == -1 && errno == EINTR { continue }
                guard n > 0 else { throw Failure.offline }
                offset += n
            }
        }
    }

    private func take(_ n: Int) throws -> Data {
        while buffer.count < n {
            guard ProcessInfo.processInfo.systemUptime < deadline else { throw Failure.offline }
            var bytes = [UInt8](repeating: 0, count: 16384)
            let count = Darwin.read(fd, &bytes, bytes.count)
            if count == -1 && errno == EINTR { continue }
            guard count > 0 else { throw Failure.offline }
            buffer.append(contentsOf: bytes.prefix(count))
        }
        let value = Data(buffer.prefix(n))
        buffer.removeFirst(n)
        return value
    }

    private func send(_ object: Object) throws {
        try frame(JSONSerialization.data(withJSONObject: object), opcode: 1)
    }

    private func frame(_ data: Data, opcode: UInt8) throws {
        guard data.count <= 65535 else { throw Failure.invalid }
        var bytes = Data([0x80 | opcode])
        if data.count < 126 { bytes.append(0x80 | UInt8(data.count)) }
        else { bytes.append(contentsOf: [0xfe, UInt8(data.count >> 8), UInt8(data.count & 255)]) }
        let mask = Self.random(4)
        bytes.append(mask)
        for (i, b) in data.enumerated() { bytes.append(b ^ mask[i % 4]) }
        try writeAll(bytes)
    }

    private func receive() throws -> Data {
        var message = Data()
        var first = true
        for _ in 0..<128 {
            let header = try take(2)
            let op = header[0] & 15
            let final = header[0] & 128 != 0
            guard header[0] & 112 == 0, header[1] < 128 else { throw Failure.invalid }
            var size = UInt64(header[1])
            if size >= 126 { size = try take(size == 126 ? 2 : 8).reduce(0) { $0 << 8 | UInt64($1) } }
            guard size <= 2_097_152 - message.count, op < 8 || (final && size <= 125) else { throw Failure.invalid }
            let payload = try take(Int(size))
            if op == 9 { try frame(payload, opcode: 10); continue }
            if op == 10 { continue }
            guard op == (first ? 1 : 0) else { throw Failure.offline }
            message.append(payload)
            if final { return message }
            first = false
        }
        throw Failure.invalid
    }
}
