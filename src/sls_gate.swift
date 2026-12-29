import Darwin
import Foundation
import XPC

let version = "0.1.0"
let bundleID = "io.github.neonmz.slskit"
let commandsFile = "/usr/local/libexec/slskit/commands.json"


let forbiddenSymbols = [
    "SLSShowSpaces",
    "SLSHideSpaces",
    "SLSManagedDisplaySetCurrentSpace",
    "SLSSetDefaultSpace",
    "SLSSpaceCreate",
    "SLSSpaceDestroy",
    "SLSMoveManagedSpaceToDisplayIndex",
    "SLSTransactionDestroySpace",
    "SLSTransactionHideSpace",
    "SLSTransactionSetManagedDisplayCurrentSpace",
]

struct GateError: Error, CustomStringConvertible {
    let message: String
    var description: String { message }
    init(_ message: String) { self.message = message }
}

struct ArgSpec {
    let name: String
    let type: String
    let values: [String: Int]?
}

struct Recipe {
    let desc: String
    let args: [ArgSpec]
    let steps: [String]
    let result: String
}

func log(_ msg: String) {
    FileHandle.standardError.write(Data("[sls_gate] \(msg)\n".utf8))
}

func randomHex(_ count: Int) -> String {
    var bytes = [UInt8](repeating: 0, count: count)
    arc4random_buf(&bytes, count)
    return bytes.map { String(format: "%02x", $0) }.joined()
}

func decodeStatus(_ status: Int32) -> Int32 {
    let sig = status & 0x7f
    if sig == 0 { return (status >> 8) & 0xff }
    return -sig
}

func coerce(_ spec: ArgSpec, _ values: [String]) throws -> (String, Int) {
    let t = spec.type
    if t == "list_uint32" || t == "carray_uint32" || t == "objcarray_uint32" {
        if values.isEmpty { throw GateError("empty list for \(spec.name)") }
        var nums: [String] = []
        for v in values {
            guard let n = Int64(v), n >= 1, n <= 0xFFFFFFFF else {
                throw GateError("invalid uint32")
            }
            nums.append(String(n))
        }
        if t == "carray_uint32" {
            return ("(uint32_t[]){" + nums.joined(separator: ",") + "}", values.count)
        }
        if t == "objcarray_uint32" {
            return ("@[" + nums.map { "@(\($0))" }.joined(separator: ",") + "]", values.count)
        }
        return (nums.joined(separator: ","), values.count)
    }

    guard let v = values.first else { throw GateError("missing argument \(spec.name)") }
    switch t {
    case "int":
        guard let n = Int64(v), n >= -0x80000000, n <= 0x7FFFFFFF else {
            throw GateError("int out of range")
        }
        return (String(n), 1)
    case "uint32", "uint32_any":
        let lo: Int64 = t == "uint32_any" ? 0 : 1
        guard let n = Int64(v), n >= lo, n <= 0xFFFFFFFF else {
            throw GateError("uint32 out of range")
        }
        return (String(n), 1)
    case "uint64":
        guard let n = UInt64(v) else { throw GateError("uint64 out of range") }
        return (String(n), 1)
    case "float":
        guard let x = Double(v) else { throw GateError("invalid float") }
        guard x.isFinite else { throw GateError("non-finite float") }
        return ("\(x)", 1)
    case "bool":
        switch v {
        case "0", "false": return ("0", 1)
        case "1", "true": return ("1", 1)
        default: throw GateError("invalid bool")
        }
    case "enum":
        guard let mapping = spec.values else { throw GateError("invalid enum value") }
        if let n = mapping[v] { return (String(n), 1) }
        guard let n = Int(v), mapping.values.contains(n) else {
            throw GateError("invalid enum value")
        }
        return (String(n), 1)
    default:
        throw GateError("unsupported arg type \(t)")
    }
}

func isIdentStart(_ c: Character) -> Bool {
    (c >= "a" && c <= "z") || (c >= "A" && c <= "Z") || c == "_"
}

func isIdentPart(_ c: Character) -> Bool {
    isIdentStart(c) || (c >= "0" && c <= "9")
}

func isAsciiDigit(_ c: Character) -> Bool {
    c >= "0" && c <= "9"
}

func substitutePlaceholders(_ tmpl: String, _ args: [String: String]) -> String {
    let chars = Array(tmpl)
    var out = ""
    var i = 0
    while i < chars.count {
        if chars[i] == "{", i + 1 < chars.count, isIdentStart(chars[i + 1]) {
            var j = i + 1
            while j < chars.count && isIdentPart(chars[j]) { j += 1 }
            if j < chars.count && chars[j] == "}" {
                let key = String(chars[(i + 1)..<j])
                if let v = args[key] {
                    out += v
                    i = j + 1
                    continue
                }
            }
        }
        out.append(chars[i])
        i += 1
    }
    return out
}

func substituteExprRefs(_ text: String, base: Int) -> String {
    let chars = Array(text)
    var out = ""
    var i = 0
    while i < chars.count {
        if chars[i] == "@", i + 1 < chars.count, isAsciiDigit(chars[i + 1]) {
            var j = i + 1
            while j < chars.count && isAsciiDigit(chars[j]) { j += 1 }
            let n = Int(String(chars[(i + 1)..<j])) ?? 0
            out += "$\(base + n)"
            i = j
            continue
        }
        out.append(chars[i])
        i += 1
    }
    return out
}

func buildExpressions(_ recipe: Recipe, _ args: [String: String], base: Int) throws -> [String] {
    var rendered: [String] = []
    for tmpl in recipe.steps {
        var text = substitutePlaceholders(tmpl, args)
        text = substituteExprRefs(text, base: base)
        if text.contains("expr -- ") {
            throw GateError("raw LLDB commands forbidden in registry")
        }
        rendered.append("expr -- " + text)
    }
    return rendered
}

func extractError(_ out: String) -> String? {
    for line in out.split(separator: "\n", omittingEmptySubsequences: false) {
        let l = String(line)
        if l.contains("error:") && !l.contains("Process is running")
            && !l.contains("Process is not running") {
            return l
        }
    }
    return nil
}

func parseResults(_ text: String) -> [String] {
    let pattern = "\\([^)]+\\) \\$\\d+ = ([^\\n]+)"
    guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
    let ns = text as NSString
    return re.matches(in: text, range: NSRange(location: 0, length: ns.length)).compactMap { m in
        let r = m.range(at: 1)
        guard r.location != NSNotFound else { return nil }
        return ns.substring(with: r)
    }
}

func writeAll(_ fd: Int32, _ bytes: [UInt8]) {
    var off = 0
    while off < bytes.count {
        let n = bytes.withUnsafeBufferPointer { buf in
            write(fd, buf.baseAddress! + off, buf.count - off)
        }
        if n < 0 {
            if errno == EINTR { continue }
            break
        }
        if n == 0 { break }
        off += n
    }
}

func writeFile(_ path: String, _ text: String) {
    let fd = open(path, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0o600)
    guard fd >= 0 else { return }
    writeAll(fd, Array(text.utf8))
    close(fd)
}

func readFileData(_ path: String) -> Data {
    let fd = open(path, O_RDONLY | O_CLOEXEC)
    guard fd >= 0 else { return Data() }
    defer { close(fd) }
    var out = Data()
    var buf = [UInt8](repeating: 0, count: 65536)
    while true {
        let n = read(fd, &buf, buf.count)
        if n > 0 {
            out.append(contentsOf: buf[0..<n])
        } else if n == 0 {
            break
        } else if errno != EINTR {
            break
        }
    }
    return out
}

func fileSize(_ path: String) -> Int {
    var st = stat()
    guard stat(path, &st) == 0 else { return 0 }
    return Int(st.st_size)
}

func mkdirp(_ path: String, _ mode: mode_t) {
    var st = stat()
    if stat(path, &st) == 0 { return }
    let parent = (path as NSString).deletingLastPathComponent
    if !parent.isEmpty && parent != path { mkdirp(parent, mode) }
    mkdir(path, mode)
}

func runCapture(_ path: String, _ args: [String]) -> (Int32, String)? {
    var fds: [Int32] = [0, 0]
    guard pipe(&fds) == 0 else { return nil }
    _ = fcntl(fds[0], F_SETFD, FD_CLOEXEC)
    _ = fcntl(fds[1], F_SETFD, FD_CLOEXEC)

    var actions: posix_spawn_file_actions_t?
    posix_spawn_file_actions_init(&actions)
    posix_spawn_file_actions_adddup2(&actions, fds[1], 1)
    posix_spawn_file_actions_addopen(&actions, 2, "/dev/null", O_WRONLY, 0)

    let argv: [UnsafeMutablePointer<CChar>?] = ([path] + args).map { strdup($0) } + [nil]
    var pid: pid_t = 0
    let rc = posix_spawn(&pid, path, &actions, nil, argv, environ)
    posix_spawn_file_actions_destroy(&actions)
    for a in argv { if let p = a { free(p) } }
    close(fds[1])
    if rc != 0 {
        close(fds[0])
        return nil
    }

    var data = Data()
    var buf = [UInt8](repeating: 0, count: 4096)
    while true {
        let n = read(fds[0], &buf, buf.count)
        if n > 0 {
            data.append(contentsOf: buf[0..<n])
        } else if n < 0 && errno == EINTR {
            continue
        } else {
            break
        }
    }
    close(fds[0])
    var status: Int32 = 0
    while waitpid(pid, &status, 0) < 0 && errno == EINTR {}
    return (decodeStatus(status), String(decoding: data, as: UTF8.self))
}

var signalPipeWrite: Int32 = -1

func onSignal(_ sig: Int32) {
    var b = UInt8(truncatingIfNeeded: sig)
    let fd = signalPipeWrite
    if fd >= 0 {
        _ = write(fd, &b, 1)
    }
}

final class Gate {
    let uid: uid_t
    let gid: gid_t
    let pubDir: String
    var privDir: String { "/var/root/.sls/\(uid)" }
    var serviceName: String { "\(bundleID).gate.\(uid)" }

    var inPath: String { privDir + "/in" }
    var outPath: String { privDir + "/out" }
    var lldbPidFile: String { privDir + "/lldb.pid" }
    var readyFile: String { pubDir + "/ready" }
    var pidFile: String { pubDir + "/gate.pid" }
    var mirrorPath: String { pubDir + "/lldb.log" }

    let lock = NSLock()
    var lldbPid: pid_t = 0
    var lldbExited = false
    var lldbStatus: Int32 = 0
    var dockPidValue: Int32 = 0
    var exprIndex = 0
    var mirrorOffset = 0
    var cleaning = false

    init() {
        let env = ProcessInfo.processInfo.environment
        var pw: passwd?
        if let name = env["SLS_USER"] {
            pw = getpwnam(name)?.pointee
        }
        if pw == nil {
            var st = stat()
            if stat("/dev/console", &st) == 0, st.st_uid != 0 {
                pw = getpwuid(st.st_uid)?.pointee
            }
        }
        guard let user = pw else {
            log("cannot determine target user (set SLS_USER)")
            exit(1)
        }
        uid = user.pw_uid
        gid = user.pw_gid
        pubDir = String(cString: user.pw_dir) + "/.local/sls"
    }

    func loadCommands() throws -> [String: Recipe] {
        let path = commandsFile
        var st = stat()
        guard stat(path, &st) == 0 else {
            throw GateError("commands registry not found")
        }
        guard st.st_uid == 0 && (st.st_mode & 0o077) == 0 else {
            throw GateError("commands registry must be root:root 0600")
        }
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        return try parseRegistry(data)
    }
}

func parseRegistry(_ data: Data) throws -> [String: Recipe] {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw GateError("commands registry must be a JSON object")
        }

        var out: [String: Recipe] = [:]
        for (name, raw) in root {
            guard let dict = raw as? [String: Any] else {
                throw GateError("invalid recipe \(name)")
            }
            let steps = dict["steps"] as? [String] ?? []
            for step in steps {
                for sym in forbiddenSymbols where step.contains(sym) {
                    throw GateError("forbidden symbol \(sym) in command \(name)")
                }
            }
            var args: [ArgSpec] = []
            if let rawArgs = dict["args"] {
                guard let arr = rawArgs as? [[String: Any]] else {
                    throw GateError("invalid args in \(name)")
                }
                for a in arr {
                    guard let n = a["name"] as? String, let t = a["type"] as? String else {
                        throw GateError("invalid arg in \(name)")
                    }
                    let values = (a["values"] as? [String: Any])?
                        .compactMapValues { ($0 as? NSNumber)?.intValue }
                    args.append(ArgSpec(name: n, type: t, values: values))
                }
            }
            let result: String
            if let r = dict["result"] as? String {
                result = r
            } else if let r = dict["result"] as? NSNumber {
                result = r.stringValue
            } else {
                result = "last"
            }
            out[name] = Recipe(desc: dict["desc"] as? String ?? "", args: args, steps: steps, result: result)
        }
        return out
}

extension Gate {
    func dockPid() throws -> Int32 {
        guard let res = runCapture("/usr/bin/pgrep", ["-u", "\(uid)", "-x", "Dock"]), res.0 == 0 else {
            throw GateError("Dock not running")
        }
        for tok in res.1.split(whereSeparator: { $0.isWhitespace }) {
            if let p = Int32(String(tok)) { return p }
        }
        throw GateError("Dock not running")
    }

    func killStaleLldb(_ pid: Int32) {
        let pattern = "lldb --no-lldbinit -o process attach --pid \(pid)"
        for sig in [SIGTERM, SIGKILL] {
            guard let res = runCapture("/usr/bin/pgrep", ["-f", pattern]), res.0 == 0 else {
                return
            }
            let pids = res.1.split(whereSeparator: { $0.isWhitespace })
                .compactMap { Int32(String($0)) }
            if pids.isEmpty { return }
            for p in pids { kill(p, sig) }
            usleep(500_000)
        }
    }

    func lldbHasExited() -> Bool {
        if lldbExited { return true }
        if lldbPid <= 0 { return false }
        var status: Int32 = 0
        let r = waitpid(lldbPid, &status, WNOHANG)
        if r == lldbPid {
            lldbExited = true
            lldbStatus = decodeStatus(status)
            return true
        }
        if r < 0 && errno == ECHILD {
            lldbExited = true
            return true
        }
        return false
    }

    func waitLldbExit(_ timeout: Double) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if lldbHasExited() { return true }
            usleep(20_000)
        }
        return lldbHasExited()
    }

    func writeFifo(_ path: String, _ text: String) {
        let fd = open(path, O_RDWR | O_CLOEXEC)
        guard fd >= 0 else { return }
        writeAll(fd, Array(text.utf8))
        close(fd)
    }

    func mirror(_ data: Data) {
        if data.count <= mirrorOffset { return }
        let chunk = data.subdata(in: mirrorOffset..<data.count)
        mirrorOffset = data.count
        let fd = open(mirrorPath, O_WRONLY | O_APPEND | O_CLOEXEC)
        guard fd >= 0 else { return }
        writeAll(fd, Array(chunk))
        close(fd)
    }

    func tailOfOutput() -> String {
        let data = readFileData(outPath)
        return String(decoding: data.suffix(1200), as: UTF8.self)
    }

    func waitMarker(_ marker: String, timeout: Double) throws -> String {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            let data = readFileData(outPath)
            let text = String(decoding: data, as: UTF8.self)
            mirror(data)
            if text.contains(marker) { return text }
            if lldbHasExited() {
                throw GateError("lldb exited with \(lldbStatus):\n\(tailOfOutput())")
            }
            usleep(20_000)
        }
        throw GateError("timeout waiting for \(marker):\n\(tailOfOutput())")
    }

    func sendAndWait(_ lines: [String], marker: String, timeout: Double = 6.0) throws -> String {
        let start = fileSize(outPath)
        writeFifo(inPath, lines.map { $0 + "\n" }.joined())
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            let data = readFileData(outPath)
            mirror(data)
            if data.count > start {
                let chunk = String(decoding: data.subdata(in: start..<data.count), as: UTF8.self)
                if chunk.contains(marker) { return chunk }
            }
            if lldbHasExited() {
                throw GateError("lldb exited with \(lldbStatus):\n\(tailOfOutput())")
            }
            usleep(20_000)
        }
        throw GateError("timeout waiting for \(marker):\n\(tailOfOutput())")
    }

    func openLldb(_ pid: Int32) throws -> String {
        mkdirp(privDir, 0o700)
        chmod(privDir, 0o700)
        killStaleLldb(pid)
        unlink(inPath)
        guard mkfifo(inPath, 0o600) == 0 else {
            throw GateError("mkfifo failed: \(String(cString: strerror(errno)))")
        }

        let outFd = open(outPath, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0o600)
        guard outFd >= 0 else { throw GateError("cannot open lldb output") }
        fchmod(outFd, 0o600)
        let inFd = open(inPath, O_RDWR | O_CLOEXEC)
        guard inFd >= 0 else {
            close(outFd)
            throw GateError("cannot open lldb input")
        }

        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        posix_spawn_file_actions_adddup2(&actions, inFd, 0)
        posix_spawn_file_actions_adddup2(&actions, outFd, 1)
        posix_spawn_file_actions_adddup2(&actions, outFd, 2)

        var attr: posix_spawnattr_t?
        posix_spawnattr_init(&attr)
        var defaults = sigset_t()
        sigemptyset(&defaults)
        sigaddset(&defaults, SIGPIPE)
        posix_spawnattr_setsigdefault(&attr, &defaults)
        posix_spawnattr_setflags(&attr, Int16(POSIX_SPAWN_SETSIGDEF))

        let argv: [UnsafeMutablePointer<CChar>?] = [
            strdup("lldb"),
            strdup("--no-lldbinit"),
            strdup("-o"),
            strdup("process attach --pid \(pid)"),
            nil,
        ]
        var newPid: pid_t = 0
        let rc = posix_spawnp(&newPid, "lldb", &actions, &attr, argv, environ)
        posix_spawn_file_actions_destroy(&actions)
        posix_spawnattr_destroy(&attr)
        for a in argv { if let p = a { free(p) } }
        close(inFd)
        close(outFd)
        guard rc == 0 else {
            throw GateError("cannot launch lldb: \(String(cString: strerror(rc)))")
        }

        lldbPid = newPid
        lldbExited = false
        dockPidValue = pid
        mirrorOffset = 0
        exprIndex = 0
        writeFile(lldbPidFile, String(newPid))
        chmod(lldbPidFile, 0o600)

        let nonce = randomHex(8)
        writeFifo(inPath, "process continue\nscript print(\"SLS_BOOT_\(nonce)\")\n")
        let result = try waitMarker("SLS_BOOT_" + nonce, timeout: 20.0)
        if !result.contains("resuming") {
            throw GateError("process continue failed:\n" + String(result.suffix(1200)))
        }
        return result
    }

    func ensureLldb() throws {
        let cur = try dockPid()
        if lldbPid > 0 && !lldbHasExited() {
            if cur == dockPidValue { return }
            let nonce = randomHex(8)
            let marker = "SLS_READY_" + nonce
            let out = try sendAndWait([
                "process detach",
                "process attach --pid \(cur)",
                "process continue",
                "script print(\"\(marker)\")",
            ], marker: marker, timeout: 30.0)
            if !out.contains("Process \(cur) stopped") {
                throw GateError("reattach to Dock \(cur) failed")
            }
            dockPidValue = cur
            log("reattached to Dock pid=\(cur)")
            return
        }
        lldbPid = 0
        lldbExited = false
        dockPidValue = 0
        _ = try openLldb(cur)
    }

    func handleRequest(_ cmd: String, _ args: [String], configs: [String: Recipe]) -> (Bool, String) {
        do {
            if cmd == "handshake" {
                return (true, "sls/\(version) commands=" + configs.keys.sorted().joined(separator: ","))
            }
            if cmd == "list" {
                var lines: [String] = []
                for name in configs.keys.sorted() {
                    let r = configs[name]!
                    let argNames = r.args.map { "<\($0.name)>" }.joined(separator: " ")
                    let c1 = name.padding(toLength: 22, withPad: " ", startingAt: 0)
                    let c2 = argNames.padding(toLength: 47, withPad: " ", startingAt: 0)
                    lines.append("  " + c1 + c2 + r.desc)
                }
                return (true, lines.joined(separator: "\n"))
            }
            guard let recipe = configs[cmd] else {
                return (false, "unknown command")
            }

            var vals: [String: String] = [:]
            var consumed = 0
            for spec in recipe.args {
                let isMulti = spec.type.hasPrefix("list_") || spec.type.hasSuffix("array_uint32")
                let slice: [String] = isMulti
                    ? Array(args[consumed...])
                    : (consumed < args.count ? [args[consumed]] : [])
                let (value, used) = try coerce(spec, slice)
                consumed += isMulti ? slice.count : used
                vals[spec.name] = value
                if isMulti {
                    vals[spec.name + "_n"] = String(used)
                }
            }
            if consumed != args.count {
                return (false, "too many arguments")
            }

            var out = ""
            do {
                lock.lock()
                defer { lock.unlock() }
                try ensureLldb()
                let exprs = try buildExpressions(recipe, vals, base: exprIndex)
                let marker = "SLS_DONE_" + randomHex(8)
                var lines = ["process interrupt"]
                lines.append(contentsOf: exprs)
                lines.append("process continue")
                lines.append("script print(\"\(marker)\")")
                out = try sendAndWait(lines, marker: marker, timeout: 6.0)
                exprIndex += exprs.count
            } catch {
                return (false, "\(error)")
            }

            if let err = extractError(out) {
                return (false, err)
            }
            let results = parseResults(out)
            let val: String
            if recipe.result == "last" {
                val = results.last?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "ok"
            } else if let idx = Int(recipe.result), idx >= 0, idx < results.count {
                val = results[idx].trimmingCharacters(in: .whitespacesAndNewlines)
            } else {
                val = "?"
            }
            return (true, val)
        } catch {
            return (false, "\(error)")
        }
    }

    func serveXPC(_ configs: [String: Recipe]) -> Never {
        let q = DispatchQueue(label: "sls.gate.listener")
        let listener = xpc_connection_create_mach_service(
            serviceName, q, UInt64(XPC_CONNECTION_MACH_SERVICE_LISTENER))
        xpc_connection_set_event_handler(listener) { [weak self] peer in
            guard let self = self, xpc_get_type(peer) == XPC_TYPE_CONNECTION else { return }
            guard xpc_connection_get_euid(peer) == self.uid else {
                xpc_connection_cancel(peer)
                return
            }
            xpc_connection_set_target_queue(peer, DispatchQueue.global())
            xpc_connection_set_event_handler(peer) { [weak self] msg in
                guard let self = self, xpc_get_type(msg) == XPC_TYPE_DICTIONARY else { return }
                let cmd = xpc_dictionary_get_string(msg, "cmd").map { String(cString: $0) } ?? ""
                var args: [String] = []
                if let arr = xpc_dictionary_get_array(msg, "args") {
                    for i in 0..<xpc_array_get_count(arr) {
                        if let s = xpc_array_get_string(arr, i) { args.append(String(cString: s)) }
                    }
                }
                let (ok, value) = self.handleRequest(cmd, args, configs: configs)
                let reply = xpc_dictionary_create_reply(msg) ?? xpc_dictionary_create(nil, nil, 0)
                xpc_dictionary_set_bool(reply, "ok", ok)
                xpc_dictionary_set_string(reply, ok ? "value" : "error", value)
                if let remote = xpc_dictionary_get_remote_connection(msg) {
                    xpc_connection_send_message(remote, reply)
                }
            }
            xpc_connection_resume(peer)
        }
        xpc_connection_resume(listener)
        dispatchMain()
    }

    func cleanup(signal sig: Int32?) {
        if cleaning { return }
        cleaning = true
        signal(SIGTERM, SIG_IGN)
        signal(SIGINT, SIG_IGN)
        log("cleanup signal=\(sig.map(String.init) ?? "None")")

        if lldbPid > 0 && !lldbHasExited() {
            writeFifo(inPath, "process detach\n")
            usleep(100_000)
            kill(lldbPid, SIGTERM)
            if !waitLldbExit(2.0) {
                kill(lldbPid, SIGKILL)
                _ = waitLldbExit(2.0)
            }
        }

        let mine: Bool
        if let s = try? String(contentsOfFile: pidFile, encoding: .utf8) {
            mine = s.trimmingCharacters(in: .whitespacesAndNewlines) == String(getpid())
        } else {
            mine = false
        }
        if mine {
            for p in [readyFile, pidFile, lldbPidFile] { unlink(p) }
        }
        exit(0)
    }

    func setupSignals() {
        var fds: [Int32] = [0, 0]
        guard pipe(&fds) == 0 else {
            log("pipe failed")
            exit(1)
        }
        _ = fcntl(fds[0], F_SETFD, FD_CLOEXEC)
        _ = fcntl(fds[1], F_SETFD, FD_CLOEXEC)
        signalPipeWrite = fds[1]
        signal(SIGTERM, onSignal)
        signal(SIGINT, onSignal)
        let readFd = fds[0]
        Thread.detachNewThread { [weak self] in
            guard let self = self else { return }
            while true {
                var b: UInt8 = 0
                let n = read(readFd, &b, 1)
                if n == 1 {
                    self.cleanup(signal: Int32(b))
                } else if n < 0 && errno == EINTR {
                    continue
                } else {
                    break
                }
            }
        }
    }

    func run() {
        umask(0o077)
        signal(SIGPIPE, SIG_IGN)
        mkdirp(privDir, 0o700)
        chmod(privDir, 0o700)
        signal(SIGHUP, SIG_IGN)
        setupSignals()

        let parent = (pubDir as NSString).deletingLastPathComponent
        mkdirp(parent, 0o700)
        chown(parent, uid, gid)
        chmod(parent, 0o700)
        mkdirp(pubDir, 0o700)
        chown(pubDir, uid, gid)
        chmod(pubDir, 0o700)
        writeFile(mirrorPath, "")
        chown(mirrorPath, uid, gid)
        chmod(mirrorPath, 0o600)

        let configs: [String: Recipe]
        do {
            configs = try loadCommands()
        } catch {
            log("startup failed: \(error)")
            exit(1)
        }

        writeFile(pidFile, String(getpid()))
        chown(pidFile, uid, gid)
        chmod(pidFile, 0o600)

        writeFile(readyFile, "ok\n")
        chown(readyFile, uid, gid)
        chmod(readyFile, 0o600)
        log("ready: gate=\(getpid()) commands=\(configs.count)")

        serveXPC(configs)
    }
}

func runSelfTest(registry: String?) -> Bool {
    var failures = 0
    func check(_ cond: Bool, _ name: String) {
        if !cond {
            failures += 1
            log("selftest failed: \(name)")
        }
    }
    func expectThrow(_ name: String, _ body: () throws -> Void) {
        do {
            try body()
            check(false, name)
        } catch {}
    }
    func spec(_ name: String, _ type: String, _ values: [String: Int]? = nil) -> ArgSpec {
        ArgSpec(name: name, type: type, values: values)
    }
    func coerceOK(_ s: ArgSpec, _ v: [String]) -> (String, Int)? {
        try? coerce(s, v)
    }

    check(coerceOK(spec("x", "int"), ["42"])?.0 == "42", "int")
    check(coerceOK(spec("x", "int"), ["-5"])?.0 == "-5", "int negative")
    expectThrow("int overflow") { _ = try coerce(spec("x", "int"), ["2147483648"]) }
    expectThrow("int junk") { _ = try coerce(spec("x", "int"), ["abc"]) }
    expectThrow("missing arg") { _ = try coerce(spec("x", "int"), []) }

    check(coerceOK(spec("x", "uint32"), ["4294967295"])?.0 == "4294967295", "uint32 max")
    expectThrow("uint32 zero") { _ = try coerce(spec("x", "uint32"), ["0"]) }
    expectThrow("uint32 overflow") { _ = try coerce(spec("x", "uint32"), ["4294967296"]) }
    check(coerceOK(spec("x", "uint32_any"), ["0"])?.0 == "0", "uint32_any zero")

    check(coerceOK(spec("x", "uint64"), ["18446744073709551615"])?.0 == "18446744073709551615", "uint64 max")
    expectThrow("uint64 negative") { _ = try coerce(spec("x", "uint64"), ["-1"]) }
    expectThrow("uint64 overflow") { _ = try coerce(spec("x", "uint64"), ["18446744073709551616"]) }

    check(coerceOK(spec("x", "float"), ["0.5"])?.0 == "0.5", "float")
    check(coerceOK(spec("x", "float"), ["1e-3"]) != nil, "float exponent")
    expectThrow("float nan") { _ = try coerce(spec("x", "float"), ["nan"]) }
    expectThrow("float inf") { _ = try coerce(spec("x", "float"), ["inf"]) }
    expectThrow("float junk") { _ = try coerce(spec("x", "float"), ["abc"]) }

    check(coerceOK(spec("x", "bool"), ["1"])?.0 == "1", "bool 1")
    check(coerceOK(spec("x", "bool"), ["true"])?.0 == "1", "bool true")
    check(coerceOK(spec("x", "bool"), ["0"])?.0 == "0", "bool 0")
    check(coerceOK(spec("x", "bool"), ["false"])?.0 == "0", "bool false")
    expectThrow("bool junk") { _ = try coerce(spec("x", "bool"), ["yes"]) }

    let lv = spec("level", "enum", ["auto": 0, "above": 5, "normal": 4])
    check(coerceOK(lv, ["above"])?.0 == "5", "enum name")
    check(coerceOK(lv, ["5"])?.0 == "5", "enum number")
    expectThrow("enum unknown") { _ = try coerce(lv, ["6"]) }
    expectThrow("enum junk") { _ = try coerce(lv, ["foo"]) }

    let list = spec("wids", "list_uint32")
    check(coerceOK(list, ["1", "2", "3"])?.0 == "1,2,3", "list_uint32")
    check(coerceOK(list, ["1", "2", "3"])?.1 == 3, "list_uint32 count")
    expectThrow("list empty") { _ = try coerce(list, []) }
    expectThrow("list zero") { _ = try coerce(list, ["0"]) }
    expectThrow("list junk") { _ = try coerce(list, ["x"]) }

    let carr = spec("wids", "carray_uint32")
    check(coerceOK(carr, ["7", "8"])?.0 == "(uint32_t[]){7,8}", "carray_uint32")
    check(coerceOK(carr, ["7", "8"])?.1 == 2, "carray_uint32 count")

    let objc = spec("wids", "objcarray_uint32")
    check(coerceOK(objc, ["7", "8"])?.0 == "@[@(7),@(8)]", "objcarray_uint32")

    let recipe = Recipe(
        desc: "",
        args: [],
        steps: ["(int)(f({wid}, {level}, {unknown}, @0, @12))"],
        result: "last"
    )
    let exprs = (try? buildExpressions(recipe, ["wid": "1", "level": "5"], base: 5)) ?? []
    check(exprs == ["expr -- (int)(f(1, 5, {unknown}, $5, $17))"], "buildExpressions")

    let bad = Recipe(desc: "", args: [], steps: ["expr -- print(1)"], result: "last")
    expectThrow("raw expr forbidden") { _ = try buildExpressions(bad, [:], base: 0) }

    let results = parseResults("(int) $0 = 42\n(unsigned int) $1 = 0.5\n")
    check(results == ["42", "0.5"], "parseResults")
    check(parseResults("no results") == [], "parseResults empty")

    check(extractError("ok\nerror: boom\nProcess is running\n") == "error: boom", "extractError")
    check(extractError("error: Process is running\n") == nil, "extractError running")
    check(extractError("all good") == nil, "extractError none")

    if let pw = getpwuid(getuid()) {
        setenv("SLS_USER", pw.pointee.pw_name, 1)
        let g = Gate()
        let cfgs = [
            "ping": Recipe(desc: "p", args: [], steps: ["(int)1"], result: "last"),
            "sublayer": Recipe(desc: "s", args: [
                ArgSpec(name: "wid", type: "uint32", values: nil),
                ArgSpec(name: "level", type: "enum", values: ["above": 5]),
            ], steps: ["1"], result: "last"),
        ]
        let hs = g.handleRequest("handshake", [], configs: cfgs)
        check(hs.0 && hs.1 == "sls/0.1.0 commands=ping,sublayer", "handleRequest handshake")
        let unk = g.handleRequest("nope", [], configs: cfgs)
        check(!unk.0 && unk.1 == "unknown command", "handleRequest unknown")
        let bad = g.handleRequest("sublayer", ["1", "nope"], configs: cfgs)
        check(!bad.0 && bad.1 == "invalid enum value", "handleRequest bad enum")
        let miss = g.handleRequest("sublayer", [], configs: cfgs)
        check(!miss.0 && miss.1 == "missing argument wid", "handleRequest missing arg")
        let extra = g.handleRequest("ping", ["1"], configs: cfgs)
        check(!extra.0 && extra.1 == "too many arguments", "handleRequest extra args")
        let list = g.handleRequest("list", [], configs: cfgs)
        check(list.0 && list.1.contains("ping") && list.1.contains("<wid> <level>"), "handleRequest list")
    }

    if let path = registry {
        do {
            let data = try Data(contentsOf: URL(fileURLWithPath: path))
            let cfgs = try parseRegistry(data)
            check(!cfgs.isEmpty, "registry empty")
            check(cfgs["ping"] != nil, "registry has ping")
            check(cfgs["window_opacity_fade"] == nil, "registry has no client-only command")
        } catch {
            check(false, "registry: \(error)")
        }
    }

    if failures == 0 {
        print("selftest ok")
        return true
    }
    log("selftest failures: \(failures)")
    return false
}

if let i = CommandLine.arguments.firstIndex(of: "--selftest") {
    let reg = i + 1 < CommandLine.arguments.count ? CommandLine.arguments[i + 1] : nil
    exit(runSelfTest(registry: reg) ? 0 : 1)
}

let gate = Gate()
gate.run()
