//
// ProbeParse.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// Reading what a probe prints (one line of JSON), the times in it, the plan's name, which kind
// of system answered, and which names may go on an ssh command line.
//

import Foundation

/// An ISO 8601 time ("2026-12-14T09:00:00.927+09:00", "...Z") as Unix time; 0 when it is not one.
/// Fractions of a second are dropped.
public func parseIsoTime(_ s: String) -> Int64 {
    let c = Array(s.utf8)
    func num(_ from: Int, _ len: Int) -> Int? {
        guard from + len <= c.count else { return nil }
        var v = 0
        for k in from..<from + len {
            guard c[k] >= 48 && c[k] <= 57 else { return nil }
            v = v * 10 + Int(c[k] - 48)
        }
        return v
    }
    guard c.count >= 19, c[4] == 45, c[7] == 45, c[10] == 84 || c[10] == 116 || c[10] == 32,
          c[13] == 58, c[16] == 58,
          let y = num(0, 4), let mo = num(5, 2), let d = num(8, 2),
          let h = num(11, 2), let mi = num(14, 2), let se = num(17, 2) else { return 0 }
    let leap = (y % 4 == 0 && y % 100 != 0) || y % 400 == 0
    let monthDays = [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
    guard mo >= 1 && mo <= 12, d >= 1 && d <= monthDays[mo - 1], h < 24, mi < 60, se < 61 else { return 0 }
    var p = 19
    if p < c.count && c[p] == 46 {
        p += 1
        while p < c.count && c[p] >= 48 && c[p] <= 57 { p += 1 }
    }
    var offset = 0
    if p < c.count {
        if c[p] == 90 || c[p] == 122 { p += 1 }
        else if c[p] == 43 || c[p] == 45 {
            let negative = c[p] == 45
            guard let oh = num(p + 1, 2), oh < 24 else { return 0 }
            var om = 0
            if p + 3 < c.count && c[p + 3] == 58 {
                guard let m = num(p + 4, 2) else { return 0 }
                om = m
                p += 6
            } else if let m = num(p + 3, 2) {
                om = m
                p += 5
            } else { p += 3 }
            offset = (oh * 60 + om) * 60
            if negative { offset = -offset }
        } else { return 0 }
    }
    guard p == c.count else { return 0 }
    // days from 1970-01-01 to y-mo-d (proleptic Gregorian)
    let yy = mo <= 2 ? y - 1 : y
    let era = (yy >= 0 ? yy : yy - 399) / 400
    let yoe = yy - era * 400
    let doy = (153 * (mo + (mo > 2 ? -3 : 9)) + 2) / 5 + d - 1
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
    let days = era * 146097 + doe - 719468
    return Int64(days) * 86400 + Int64(h * 3600 + mi * 60 + se) - Int64(offset)
}

/// "max" + "default_claude_max_5x" -> "Max 5x"; the multiplier is the last part of the tier.
public func planLabel(_ plan: String?, _ tier: String?) -> String {
    var p = plan ?? ""
    if let f = p.first { p = f.uppercased() + p.dropFirst() }
    if let tier = tier, let u = tier.lastIndex(of: "_") {
        let m = tier[tier.index(after: u)...]
        if let first = m.first, first.isASCII, first.isNumber, m.contains("x") {
            return p.isEmpty ? String(m) : p + " " + m
        }
    }
    return p
}

private func errorCode(_ e: String) -> ErrorCode {
    if e.hasPrefix("NOLOGIN") { return .noLogin }
    if e.hasPrefix("NOCLAUDE") { return .noClaude }
    if e.hasPrefix("EXPIRED") { return .expired }
    if e.hasPrefix("NET") { return .net }
    if e.hasPrefix("REPLY") { return .reply }
    return .other
}

/// A JSON number; nil for null, a missing key, a text or a boolean.
private func number(_ v: Any?) -> Double? {
    guard let n = v as? NSNumber, !isBoolean(n) else { return nil }
    return n.doubleValue
}

/// NSNumber holds the booleans of JSON too: true and false are not numbers.
private func isBoolean(_ n: NSNumber) -> Bool {
    #if canImport(Darwin)
    return CFGetTypeID(n) == CFBooleanGetTypeID()
    #else
    let t = String(cString: n.objCType)
    return t == "c" || t == "B"
    #endif
}

/// One line printed by a probe; nil when it is not a probe's answer.
public func parseProbeLine(_ text: String) -> ProbeResult? {
    guard let data = text.data(using: .utf8),
          let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let ok = obj["ok"] as? Bool else { return nil }
    var r = ProbeResult()
    r.ok = ok
    r.off = obj["off"] as? Bool ?? false
    r.noSSH = obj["no_ssh"] as? Bool ?? false
    if let v = number(obj["measured"]), v > 0, v < 1e12 { r.measuredAt = Int64(v) }
    r.s5h = number(obj["s5h"])
    r.week = number(obj["week"])
    if let s = obj["s5h_reset"] as? String { r.s5hReset = parseIsoTime(s) }
    if let s = obj["week_reset"] as? String { r.weekReset = parseIsoTime(s) }
    if let v = number(obj["login_ends"]) { r.loginEnds = Int64(v) }
    for k in 1...2 {
        guard let name = obj["m\(k)_name"] as? String, !name.isEmpty else { break }
        let reset = (obj["m\(k)_reset"] as? String).map(parseIsoTime) ?? 0
        r.models.append(ModelLimit(name: name, pct: number(obj["m\(k)"]) ?? 0, reset: reset))
    }
    r.plan = planLabel(obj["plan"] as? String, obj["tier"] as? String)
    if !ok {
        let e = String((obj["error"] as? String ?? "").prefix(199))
        r.errCode = errorCode(e)
        r.errText = e
    }
    return r
}

/// "uname -s || ver" answered "Linux", "Darwin"... or "Microsoft Windows [Version ...]".
public func detectOs(_ out: String) -> SystemKind {
    if out.contains("Microsoft Windows") { return .windows }
    return out.unicodeScalars.contains { $0.isASCII && CharacterSet.letters.contains($0) } ? .posix : .auto
}

/// Host and user names go on a command line: letters, digits and . - _ : @ % [ ] only, and
/// never a leading hyphen, so neither can be taken for an option of ssh.
public func sshNameValid(_ s: String, allowEmpty: Bool) -> Bool {
    if s.isEmpty { return allowEmpty }
    if s.hasPrefix("-") { return false }
    let allowed = Set(".-_:@%[]".unicodeScalars)
    return s.unicodeScalars.allSatisfy { ($0.isASCII && CharacterSet.alphanumerics.contains($0)) || allowed.contains($0) }
}

/// The probe's answer: the last {"ok"... in the output, up to the end of its line.
public func lastJsonLine(_ text: String) -> String? {
    guard let r = text.range(of: "{\"ok\"", options: .backwards) else { return nil }
    let rest = text[r.lowerBound...]
    // "\r\n" is one Character in Swift: any line break ends the line
    let line = rest.split(maxSplits: 1, omittingEmptySubsequences: false, whereSeparator: \.isNewline).first ?? rest
    return String(line).trimmingCharacters(in: .whitespacesAndNewlines)
}

/// The first line ssh printed on its error output that is not one of its notices.
public func sshReason(_ err: String) -> String {
    for l in err.split(whereSeparator: \.isNewline) {
        let t = l.trimmingCharacters(in: .whitespaces)
        if !t.isEmpty && !t.hasPrefix("**") && !t.contains("Warning: Permanently added") { return String(t.prefix(199)) }
    }
    return ""
}
