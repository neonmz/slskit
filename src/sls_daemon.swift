import Darwin
import Foundation
import XPC

let home = ProcessInfo.processInfo.environment["HOME"] ?? NSHomeDirectory()
let pubDir = home + "/.local/sls"
let gatePidFile = pubDir + "/gate.pid"
let readyFile = pubDir + "/ready"
let logPath = pubDir + "/gate.log"
let bundleID = "io.github.neonmz.slskit"
let serviceName = "\(bundleID).gate.\(getuid())"
let helperBin = "/usr/local/libexec/slskit/sls_gate"
let privDir = "/var/root/.sls/\(getuid())"
let plistDst = "/Library/LaunchDaemons/\(serviceName).plist"
let jobTarget = "system/\(serviceName)"
let gatePattern = NSRegularExpression.escapedPattern(for: helperBin)
let xpcQueue = DispatchQueue(label: "sls_daemon.xpc")

func stderrWrite(_ s: String) {
    FileHandle.standardError.write(Data(s.utf8))
}

func fail(_ msg: String) -> Never {
    stderrWrite(msg + "\n")
    exit(1)
}

@discardableResult
func run(_ path: String, _ args: [String], quiet: Bool = true) -> Int32 {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: path)
    p.arguments = args
    if quiet {
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
    }
    do {
        try p.run()
    } catch {
        return -1
    }
    p.waitUntilExit()
    return p.terminationStatus
}

func capture(_ path: String, _ args: [String]) -> (Int32, String) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: path)
    p.arguments = args
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = pipe
    do {
        try p.run()
    } catch {
        return (-1, "")
    }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return (p.terminationStatus, String(decoding: data, as: UTF8.self))
}

@discardableResult
func sudoRun(_ args: [String], quiet: Bool = true) -> Int32 {
    run("/usr/bin/sudo", ["-n"] + args, quiet: quiet)
}

func sudoCapture(_ args: [String]) -> (Int32, String) {
    capture("/usr/bin/sudo", ["-n"] + args)
}

func readTrimmed(_ path: String) -> String? {
    guard let s = try? String(contentsOfFile: path, encoding: .utf8) else { return nil }
    return s.trimmingCharacters(in: .whitespacesAndNewlines)
}

func alive(_ pid: Int32) -> Bool {
    if pid <= 0 { return false }
    if kill(pid, 0) == 0 { return true }
    return errno == EPERM
}

func handshake() -> Bool {
    let conn = xpc_connection_create_mach_service(
        serviceName, xpcQueue, UInt64(XPC_CONNECTION_MACH_SERVICE_PRIVILEGED))
    xpc_connection_set_event_handler(conn) { _ in }
    xpc_connection_resume(conn)
    defer { xpc_connection_cancel(conn) }

    let msg = xpc_dictionary_create(nil, nil, 0)
    xpc_dictionary_set_string(msg, "cmd", "handshake")
    xpc_dictionary_set_value(msg, "args", xpc_array_create(nil, 0))

    let sem = DispatchSemaphore(value: 0)
    var ok = false
    var replyText = ""
    xpc_connection_send_message_with_reply(conn, msg, xpcQueue) { reply in
        defer { sem.signal() }
        if xpc_get_type(reply) == XPC_TYPE_DICTIONARY, xpc_dictionary_get_bool(reply, "ok"),
           let p = xpc_dictionary_get_string(reply, "value") {
            ok = true
            replyText = String(cString: p)
        }
    }
    if sem.wait(timeout: .now() + 2) == .timedOut { return false }
    return ok && replyText.hasPrefix("sls/")
}

func pgrepRunning(_ pattern: String) -> Bool {
    capture("/usr/bin/pgrep", ["-f", pattern]).0 == 0
}

func lldbPatterns() -> [String] {
    let out = capture("/usr/bin/pgrep", ["-u", "\(getuid())", "-x", "Dock"]).1
    return out.split(whereSeparator: { $0.isWhitespace }).map {
        "lldb --no-lldbinit -o process attach --pid \($0)"
    }
}

func stopStale() {
    sudoRun(["pkill", "-TERM", "-f", gatePattern])
    for p in lldbPatterns() { sudoRun(["pkill", "-TERM", "-f", p]) }
    var i = 0
    while i < 20 {
        if !pgrepRunning(gatePattern) && lldbPatterns().allSatisfy({ !pgrepRunning($0) }) { break }
        usleep(100_000)
        i += 1
    }
    sudoRun(["pkill", "-KILL", "-f", gatePattern])
    for p in lldbPatterns() { sudoRun(["pkill", "-KILL", "-f", p]) }
}

func start() -> Never {
    if handshake() {
        print("gatekeeper already running: pid=\(readTrimmed(gatePidFile) ?? "")")
        exit(0)
    }
    guard FileManager.default.isExecutableFile(atPath: helperBin) else {
        fail("gate not installed: \(helperBin) (run make install)")
    }
    guard FileManager.default.fileExists(atPath: plistDst) else {
        fail("launchd plist not installed: \(plistDst) (run make install)")
    }

    let sv = run("/usr/bin/sudo", ["-v"], quiet: false)
    if sv != 0 { exit(sv) }

    stopStale()

    let fm = FileManager.default
    try? fm.createDirectory(atPath: pubDir, withIntermediateDirectories: true,
                            attributes: [.posixPermissions: 0o700])
    chmod(pubDir, 0o700)
    var st = stat()
    if stat(pubDir, &st) == 0 && (st.st_uid != getuid() || st.st_gid != getgid()) {
        sudoRun(["chown", "-R", "\(getuid()):\(getgid())", pubDir])
    }
    sudoRun(["rm", "-f", readyFile, gatePidFile])
    var logFd = open(logPath, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0o600)
    if logFd < 0 {
        sudoRun(["rm", "-f", logPath])
        logFd = open(logPath, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0o600)
    }
    if logFd < 0 { fail("cannot write \(logPath)") }
    close(logFd)

    sudoRun(["launchctl", "bootout", jobTarget])
    var w = 0
    while w < 30 && pgrepRunning(gatePattern) {
        usleep(100_000)
        w += 1
    }
    let (rc, out) = sudoCapture(["launchctl", "bootstrap", "system", plistDst])
    if rc != 0 {
        let msg = out.trimmingCharacters(in: .whitespacesAndNewlines)
        stderrWrite("startup failed: launchctl bootstrap: \(msg)\n")
        stopStale()
        exit(1)
    }

    var i = 0
    var ready = false
    while i < 600 {
        if fm.fileExists(atPath: readyFile), fm.fileExists(atPath: gatePidFile), handshake() {
            ready = true
            break
        }
        if i > 5 && !pgrepRunning(gatePattern) { break }
        usleep(100_000)
        i += 1
    }

    if ready {
        let gp = readTrimmed(gatePidFile) ?? ""
        let lldbOut = sudoCapture(["cat", "\(privDir)/lldb.pid"]).1
        let lp = lldbOut.trimmingCharacters(in: .whitespacesAndNewlines)
        print("started: gatekeeper=\(gp) lldb=\(lp.isEmpty ? "on-demand" : lp)")
        print("service: \(serviceName) (launchd system)")
        exit(0)
    }

    stderrWrite("startup failed; gate.log:\n")
    if let log = try? String(contentsOfFile: logPath, encoding: .utf8) {
        stderrWrite(log)
    }
    sudoRun(["launchctl", "bootout", jobTarget])
    stopStale()
    exit(1)
}

func stop() -> Never {
    let gpid = readTrimmed(gatePidFile).flatMap { Int32($0) }
    let running = (gpid.map { alive($0) } ?? false) || handshake()
    if running {
        let sv = run("/usr/bin/sudo", ["-v"], quiet: false)
        if sv != 0 { exit(sv) }
        sudoRun(["launchctl", "bootout", jobTarget])
        var i = 0
        while i < 30 {
            let pidAlive = gpid.map { alive($0) } ?? false
            if !pidAlive && !pgrepRunning(gatePattern) { break }
            usleep(100_000)
            i += 1
        }
        if let gpid = gpid, alive(gpid) {
            sudoRun(["kill", "\(gpid)"])
            usleep(200_000)
            if alive(gpid) {
                fail("stop failed: gatekeeper \(gpid) still alive")
            }
        }
        stopStale()
    }
    print("stopped")
    exit(0)
}

func status() -> Never {
    if let pidText = readTrimmed(gatePidFile), let gpid = Int32(pidText), alive(gpid) {
        print("gatekeeper: \(gpid) (alive)")
        let lldbOut = capture("/usr/bin/pgrep", ["-P", "\(gpid)", "-x", "lldb"]).1
        let lldbPid = lldbOut.split(whereSeparator: { $0.isWhitespace }).first.map(String.init) ?? ""
        print("lldb:       \(lldbPid.isEmpty ? "on-demand" : lldbPid)")
        let dockOut = capture("/usr/bin/pgrep", ["-x", "Dock"]).1
        let dockPid = dockOut.split(whereSeparator: { $0.isWhitespace }).first.map(String.init) ?? ""
        print("dock:       \(dockPid)")

        fflush(stdout)
        let ls = Process()
        ls.executableURL = URL(fileURLWithPath: "/bin/ls")
        ls.arguments = ["-ld", pubDir, gatePidFile, logPath]
        ls.standardError = FileHandle.nullDevice
        if (try? ls.run()) != nil { ls.waitUntilExit() }
    } else if handshake() {
        print("gatekeeper: running (mach service \(serviceName))")
    } else {
        let staleOut = capture("/usr/bin/pgrep", ["-f", gatePattern]).1
        let stale = staleOut.split(whereSeparator: { $0.isWhitespace }).last.map(String.init) ?? ""
        if !stale.isEmpty {
            print("gatekeeper: stale pid=\(stale) (no endpoint; run start to recover)")
        } else {
            print("gatekeeper: not running")
        }
    }
    exit(0)
}

let cmd = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "status"
switch cmd {
case "start":
    start()
case "stop":
    stop()
case "status":
    status()
default:
    stderrWrite("usage: \(CommandLine.arguments[0]) [start|stop|status]\n")
    exit(2)
}
