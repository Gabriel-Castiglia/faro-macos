//
// Last.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 23, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// The last good answer of each computer, kept in last.json so that a computer that is switched
// off still shows its numbers after Faro starts again. Each one is written as a probe's own
// answer, with "measured" and "off", and read back the same way.
//

import Foundation

public enum LastAnswers {
    static var file: String { Config.directory + "/last.json" }

    /// What tells one computer from another: how it is reached, not its name.
    static func key(_ s: Source) -> String { s.kind == .local ? "local" : "\(s.user)@\(s.host):\(s.port)" }

    static func answer(_ u: Usage) -> [String: Any]? {
        guard u.have else { return nil }
        let iso = ISO8601DateFormatter(), r = u.last
        func time(_ t: Int64) -> String { iso.string(from: Date(timeIntervalSince1970: TimeInterval(t))) }
        var o: [String: Any] = ["ok": true, "measured": u.goodAt, "off": u.off, "no_ssh": u.noSSH, "plan": r.plan]
        if let v = r.s5h { o["s5h"] = v }
        if let v = r.week { o["week"] = v }
        if r.s5hReset > 0 { o["s5h_reset"] = time(r.s5hReset) }
        if r.weekReset > 0 { o["week_reset"] = time(r.weekReset) }
        if r.loginEnds > 0 { o["login_ends"] = r.loginEnds }
        for (k, m) in r.models.prefix(2).enumerated() {
            o["m\(k + 1)_name"] = m.name
            o["m\(k + 1)"] = m.pct
            if m.reset > 0 { o["m\(k + 1)_reset"] = time(m.reset) }
        }
        return o
    }

    static func text(_ sources: [Source], _ usage: [Usage]) -> Data? {
        var all: [String: Any] = [:]
        for (s, u) in zip(sources, usage) { if let a = answer(u) { all[key(s)] = a } }
        return try? JSONSerialization.data(withJSONObject: all, options: [.prettyPrinted, .sortedKeys])
    }

    static func read(_ data: Data, _ sources: [Source], now: Int64) -> [Usage] {
        let all = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        return sources.map { s in
            var u = Usage()
            if let o = all[key(s)], JSONSerialization.isValidJSONObject(o),
               let d = try? JSONSerialization.data(withJSONObject: o),
               let r = parseProbeLine(String(decoding: d, as: UTF8.self)), r.ok { u.take(r, at: now) }
            return u
        }
    }

    public static func save(_ sources: [Source], _ usage: [Usage]) {
        guard let d = text(sources, usage) else { return }
        let fm = FileManager.default
        try? fm.createDirectory(atPath: Config.directory, withIntermediateDirectories: true,
                                attributes: [.posixPermissions: 0o700])
        fm.createFile(atPath: file, contents: d, attributes: [.posixPermissions: 0o600])
    }

    public static func load(_ sources: [Source]) -> [Usage] {
        read(FileManager.default.contents(atPath: file) ?? Data(), sources, now: unixNow())
    }
}
