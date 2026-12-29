import AppKit
import CoreGraphics
import Darwin
import Foundation
import XPC

let serviceName = "io.github.neonmz.slskit.gate.\(getuid())"
let xpcQueue = DispatchQueue(label: "slsctl.xpc")

func die(_ msg: String) -> Never {
    FileHandle.standardError.write(Data(("slsctl: " + msg + "\n").utf8))
    exit(1)
}

func requestOnce(_ parts: [String]) -> (replied: Bool, ok: Bool, text: String) {
    let conn = xpc_connection_create_mach_service(
        serviceName, xpcQueue, UInt64(XPC_CONNECTION_MACH_SERVICE_PRIVILEGED))
    xpc_connection_set_event_handler(conn) { _ in }
    xpc_connection_resume(conn)
    defer { xpc_connection_cancel(conn) }

    let msg = xpc_dictionary_create(nil, nil, 0)
    xpc_dictionary_set_string(msg, "cmd", parts.first ?? "handshake")
    let arr = xpc_array_create(nil, 0)
    for a in parts.dropFirst() {
        xpc_array_append_value(arr, xpc_string_create(a))
    }
    xpc_dictionary_set_value(msg, "args", arr)

    let sem = DispatchSemaphore(value: 0)
    var ok = false
    var text = ""
    var replied = false
    xpc_connection_send_message_with_reply(conn, msg, xpcQueue) { reply in
        defer { sem.signal() }
        guard xpc_get_type(reply) == XPC_TYPE_DICTIONARY else {
            text = "gateway not running: sls_daemon start"
            return
        }
        replied = true
        ok = xpc_dictionary_get_bool(reply, "ok")
        if let p = xpc_dictionary_get_string(reply, ok ? "value" : "error") {
            text = String(cString: p)
        }
    }
    if sem.wait(timeout: .now() + 60) == .timedOut {
        return (false, false, "gateway timeout")
    }
    return (replied, ok, text)
}

func request(_ parts: [String]) -> String {
    var res = (replied: false, ok: false, text: "gateway not running: sls_daemon start")
    for attempt in 0..<5 {
        res = requestOnce(parts)
        if res.replied { break }
        if res.text != "gateway not running: sls_daemon start" { die(res.text) }
        if attempt < 4 { usleep(100_000) }
    }
    if !res.replied { die(res.text) }
    if !res.ok { die("ERR " + res.text) }
    return res.text
}

func windowList() -> [[String: Any]] {
    return CGWindowListCopyWindowInfo(
        [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID
    ) as? [[String: Any]] ?? []
}

func eligible(_ info: [String: Any]) -> Bool {
    guard let layer = info[kCGWindowLayer as String] as? Int, (0...3).contains(layer) else { return false }
    return (info[kCGWindowNumber as String] as? Int ?? 0) > 0
}

func resolve(_ sel: String) -> String {
    let list = windowList()
    if sel == "mouse" {
        let loc = CGEvent(source: nil)?.location ?? CGPoint.zero
        for info in list {
            guard eligible(info), let wid = info[kCGWindowNumber as String] as? Int else { continue }
            guard let b = info[kCGWindowBounds as String] as? [String: Any],
                  let x = b["X"] as? Double, let y = b["Y"] as? Double,
                  let w = b["Width"] as? Double, let h = b["Height"] as? Double else { continue }
            if loc.x >= x && loc.x <= x + w && loc.y >= y && loc.y <= y + h {
                return String(wid)
            }
        }
        die("no window under cursor")
    }
    if sel == "focused" {
        let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier ?? -1
        for info in list {
            guard eligible(info), (info[kCGWindowOwnerPID as String] as? Int ?? -2) == pid else { continue }
            return String(info[kCGWindowNumber as String] as! Int)
        }
        die("no focused window")
    }
    guard UInt64(sel) != nil else {
        die("invalid window selector '\(sel)' (expected mouse, focused, or a numeric window id)")
    }
    return sel
}

func lastValue(_ reply: String) -> String {
    return reply.split(separator: " ").last.map(String.init) ?? "0"
}

let args = Array(CommandLine.arguments.dropFirst())
if args.isEmpty || args[0] == "-h" || args[0] == "--help" {
    print("Usage: slsctl <command> [args...] | --list")
    print("Window selectors: mouse, focused, or a numeric window id.")
    exit(0)
}
if args[0] == "--list" {
    print(request(["handshake"]))
    print(request(["list"]))
    exit(0)
}

var cmd = args[0]
var rest = Array(args.dropFirst())
if !rest.isEmpty {
    rest[0] = resolve(rest[0])
}

if cmd == "sublayer_toggle" {
    let wid = rest.first ?? resolve("mouse")
    let current = Int(lastValue(request(["get_sublevel", wid]))) ?? 0
    let target = current == 0 ? "above" : "normal"
    print("OK " + request(["sublayer", wid, target]))
    exit(0)
}

if (cmd == "window_sticky" || cmd == "window_shadow") && rest.count == 2 {
    let on = ["1", "true", "on"].contains(rest[1])
    cmd = cmd + "_" + (on ? "on" : "off")
    rest = [rest[0]]
}

if cmd == "window_opacity_fade" && rest.count == 3 {
    let wid = rest[0]
    guard let alpha = Double(rest[1]), let duration = Double(rest[2]) else {
        die("usage: window_opacity_fade <wid|mouse|focused> <alpha> <seconds>")
    }
    let start = Double(lastValue(request(["get_alpha", wid]))) ?? 1.0
    let steps = max(2, min(40, Int(duration / 0.01)))
    var reply = ""
    for i in 1...steps {
        let v = start + (alpha - start) * (Double(i) / Double(steps))
        reply = request(["window_opacity", wid, String(v)])
        usleep(useconds_t(duration / Double(steps) * 1_000_000))
    }
    print("OK " + reply)
    exit(0)
}

print("OK " + request([cmd] + rest))
