//
// Probe.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// Measuring one computer. Another computer is measured by a small script that runs there
// (Probes.swift: the same probe_posix.py and probe_windows.ps1 as the Linux and Windows
// versions), fed to it over ssh, so its sign-in token never leaves it. This Mac is measured by
// Faro itself, the same way probe_posix.py does it, so that no python3 is needed here: it reads
// the sign-in Claude Code keeps (the login keychain, or ~/.claude/.credentials.json), asks
// Anthropic for the usage and builds the same one-line answer the scripts print.
//

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

let probeSeconds = 150.0        // a token renewal on a slow computer takes a while
let detectSeconds = 30.0
let sshPath = "/usr/bin/ssh"

/// "iex ([Console]::In.ReadToEnd())" in UTF-16 and base64: PowerShell runs whatever arrives on
/// its standard input as one script. Encoded, it reads the same to cmd.exe and to PowerShell,
/// whichever of the two the SSH server of a Windows computer starts.
let psRemote = "powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand " +
    "aQBlAHgAIAAoAFsAQwBvAG4AcwBvAGwAZQBdADoAOgBJAG4ALgBSAGUAYQBkAFQAbwBFAG4AZAAoACkAKQA="

/// The Windows probe as one PowerShell command line, without comment or blank lines, so that it
/// does not travel on standard input: over a slow or lossy link (a VPN, measured on 16-dec-2026)
/// the end of that input sometimes never reached PowerShell on a Windows SSH server, and the
/// measurement hung until its time ran out (12 of 19 tries; on the command line, 0 of 6). nil when
/// it would not fit under the 8191 characters cmd.exe takes; the probe then goes on standard input.
let psProbeCommand: String? = {
    let script = Probes.windows.components(separatedBy: "\n").filter {
        let t = $0.trimmingCharacters(in: .whitespaces)
        return !t.isEmpty && !t.hasPrefix("#")
    }.joined(separator: "\n")
    var d = Data()
    for u in script.utf16 { d.append(UInt8(u & 0xff)); d.append(UInt8(u >> 8)) }
    let line = "powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand " + d.base64EncodedString()
    return line.utf8.count <= 8000 ? line : nil
}()

/// The ssh command that reaches `s` and runs `remote` there; nil when the settings cannot make
/// a safe one.
public func sshArguments(_ s: Source, _ remote: String) -> [String]? {
    guard sshNameValid(s.host, allowEmpty: false), sshNameValid(s.user, allowEmpty: true),
          !s.key.contains("\"") else { return nil }
    // BatchMode: a password prompt would wait forever with nobody to answer it. accept-new: the
    // first connection to a computer records its key, and a changed key is refused.
    var a = ["-T", "-o", "BatchMode=yes", "-o", "ConnectTimeout=15", "-o", "ServerAliveInterval=10",
             "-o", "StrictHostKeyChecking=accept-new"]
    if s.port != 22 && s.port > 0 { a += ["-p", String(s.port)] }
    if !s.key.isEmpty { a += ["-i", (s.key as NSString).expandingTildeInPath, "-o", "IdentitiesOnly=yes"] }
    if !s.user.isEmpty { a += ["-l", s.user] }
    return a + ["--", s.host, remote]
}

/// Measures one computer on this thread, waiting for the answer.
public func probeMeasure(_ s: Source) -> ProbeResult {
    var r = ProbeResult()
    r.id = s.id
    if s.kind == .local {
        r = parseProbeLine(LocalProbe.answer()) ?? r
        r.id = s.id
        r.osFound = .posix
        return r
    }
    guard FileManager.default.isExecutableFile(atPath: sshPath) else { r.errCode = .noSSH; return r }

    // which kind of system is on the other side, asked once and remembered for the session
    var os = s.os != .auto ? s.os : s.osFound
    if os == .auto {
        guard let a = sshArguments(s, "uname -s || ver") else { r.errCode = .start; return r }
        let res = runProgram(sshPath, a, seconds: detectSeconds)
        os = detectOs(res.out)
        if os == .auto {
            r.errCode = res.status == 124 ? .timeout : res.status < 0 ? .start : .ssh
            r.errText = sshReason(res.err)
            return r
        }
    }
    r.osFound = os

    let res: RunResult
    if os == .windows, let line = psProbeCommand {
        // -n: nothing on standard input, so nothing for the other side to wait for
        guard let a = sshArguments(s, line) else { r.errCode = .start; return r }
        res = runProgram(sshPath, ["-n"] + a, seconds: probeSeconds)
    } else {
        guard let a = sshArguments(s, os == .windows ? psRemote : "python3 -") else { r.errCode = .start; return r }
        res = runProgram(sshPath, a, input: os == .windows ? Probes.windows : Probes.posix, seconds: probeSeconds)
    }
    if let line = lastJsonLine(res.out), var answer = parseProbeLine(line) {
        answer.id = s.id
        answer.osFound = os
        if !answer.ok && answer.errCode == .none { answer.errCode = .other }
        answer.reach = .answers
        return answer
    }
    r.errCode = res.status == 124 ? .timeout : res.status < 0 ? .start : .ssh
    r.errText = sshReason(res.err)
    return r
}

/// Measures on a thread of its own; `done` runs on the main queue. `fails`: how many measurements
/// of this computer in a row have failed before this one.
public func probeStart(_ s: Source, fails: Int = 0, done: @escaping (ProbeResult) -> Void) {
    DispatchQueue.global(qos: .utility).async {
        var r = probeMeasure(s)
        if !r.ok && r.reach == .unknown && fails + 1 >= failuresBeforePing && mayBeOff(r) { r.reach = checkReach(s) }
        DispatchQueue.main.async { done(r) }
    }
}

// ------------------------------------------------------------------ this Mac

public enum LocalProbe {
    static let usageURL = "https://api.anthropic.com/api/oauth/usage"

    static func configDir() -> String {
        if let d = ProcessInfo.processInfo.environment["CLAUDE_CONFIG_DIR"], !d.isEmpty { return d }
        return FileManager.default.homeDirectoryForCurrentUser.path + "/.claude"
    }

    /// Where the self-test looks: a folder that does not exist, and no keychain.
    static var testing = false

    /// The claudeAiOauth block Claude Code keeps, or nil when this user never signed in.
    static func readSignIn() -> [String: Any]? {
        let path = (testing ? "/nonexistent/faro-selftest" : configDir()) + "/.credentials.json"
        var data = FileManager.default.contents(atPath: path)
        #if os(macOS)
        if data == nil && !testing {
            let r = runProgram("/usr/bin/security", ["find-generic-password", "-s", "Claude Code-credentials", "-w"],
                               seconds: 20)
            if r.status == 0 { data = r.out.data(using: .utf8) }
        }
        #endif
        guard let d = data, let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return nil }
        return obj["claudeAiOauth"] as? [String: Any]
    }

    /// Asks Claude Code to renew its access token (print mode, no settings, no session kept).
    /// A local command: no model turn, nothing spent from the plan.
    static func renew() throws {
        guard let claude = findClaude() else { throw ProbeError("NOCLAUDE") }
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        _ = runProgram(claude, ["-p", "/usage", "--setting-sources=", "--no-session-persistence"], seconds: 90,
                       directory: home)
    }

    struct ProbeError: Error { let text: String; init(_ t: String) { text = t } }

    static func int64(_ v: Any?) -> Int64 { (v as? NSNumber)?.int64Value ?? 0 }

    /// GET with the token, waiting at most 20 seconds.
    static func fetchUsage(_ token: String) throws -> [String: Any] {
        var rq = URLRequest(url: URL(string: usageURL)!, timeoutInterval: 20)
        rq.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        rq.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        rq.setValue("claude-code/2.1", forHTTPHeaderField: "User-Agent")
        let sem = DispatchSemaphore(value: 0)
        let body = Box<Data?>(nil), failure = Box<String?>(nil)
        URLSession.shared.dataTask(with: rq) { d, resp, e in
            if let e = e { failure.value = e.localizedDescription }
            else if let h = resp as? HTTPURLResponse, h.statusCode != 200 { failure.value = "HTTP Error \(h.statusCode)" }
            body.value = d
            sem.signal()
        }.resume()
        if sem.wait(timeout: .now() + 25) == .timedOut { throw ProbeError("NET timed out") }
        if let f = failure.value { throw ProbeError("NET " + f) }
        guard let b = body.value, let u = try? JSONSerialization.jsonObject(with: b) as? [String: Any] else {
            throw ProbeError("REPLY " + String(text(body.value ?? Data()).prefix(150)))
        }
        return u
    }

    /// The answer of a user who never signed in, without touching the keychain or the network.
    static func answerForTest() -> String {
        testing = true
        defer { testing = false }
        return answer()
    }

    /// The same one line of JSON probe_posix.py prints.
    public static func answer() -> String {
        var out: [String: Any] = ["ok": false, "host": Config.systemHostName()]
        do {
            guard var c = readSignIn(), c["accessToken"] is String else { throw ProbeError("NOLOGIN") }
            let now = unixNow()
            if int64(c["expiresAt"]) / 1000 < now + 120 {
                try renew()
                c = readSignIn() ?? [:]
                if int64(c["expiresAt"]) / 1000 < now { throw ProbeError("EXPIRED") }
            }
            out["plan"] = c["subscriptionType"]
            out["tier"] = c["rateLimitTier"]
            if c["refreshTokenExpiresAt"] != nil { out["login_ends"] = int64(c["refreshTokenExpiresAt"]) / 1000 }
            guard let token = c["accessToken"] as? String else { throw ProbeError("NOLOGIN") }
            let u = try fetchUsage(token)
            let five = u["five_hour"] as? [String: Any], week = u["seven_day"] as? [String: Any]
            if five == nil && week == nil {
                let raw = (try? JSONSerialization.data(withJSONObject: u)).map(text) ?? ""
                throw ProbeError("REPLY " + String(raw.prefix(150)))
            }
            if let f = five { out["s5h"] = f["utilization"]; out["s5h_reset"] = f["resets_at"] }
            if let w = week { out["week"] = w["utilization"]; out["week_reset"] = w["resets_at"] }
            // weekly limits of one model (Fable, for one), when the plan has them: m1_*, m2_*
            var k = 0
            for case let lim as [String: Any] in (u["limits"] as? [Any] ?? []) {
                let scope = lim["scope"] as? [String: Any], model = scope?["model"] as? [String: Any]
                guard k < 2, lim["kind"] as? String == "weekly_scoped", let name = model?["display_name"] as? String,
                      !name.isEmpty else { continue }
                k += 1
                out["m\(k)_name"] = name
                let precise = lim["percent_precise"]
                out["m\(k)"] = precise == nil || precise is NSNull ? lim["percent"] : precise
                out["m\(k)_reset"] = lim["resets_at"]
            }
            out["ok"] = true
        } catch let e as ProbeError {
            out["error"] = String(e.text.split(whereSeparator: \.isWhitespace).joined(separator: " ").prefix(200))
        } catch {
            out["error"] = String(describing: error).prefix(200).description
        }
        // null values (NSNull) and missing ones read the same to parseProbeLine
        let clean = out.filter { !($0.value is NSNull) }
        guard let d = try? JSONSerialization.data(withJSONObject: clean, options: [.sortedKeys]) else {
            return "{\"ok\":false,\"error\":\"REPLY\"}"
        }
        return text(d)
    }
}
