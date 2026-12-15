//
// SelfTest.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// Faro --selftest (and faro-selftest): known answers for the parts that need no network and no
// window: reading what the probes print, times, plan names, names allowed on an ssh command
// line, the session pings and their LaunchAgent, the settings file, versions, releases and
// signatures, and the texts in the three languages. The result is the number of failures.
//

import Foundation

public enum SelfTest {
    static var fails = 0, count = 0

    static func check(_ what: String, _ ok: Bool) {
        count += 1
        if !ok { fails += 1 }
        print((ok ? "ok    " : "FAIL  ") + what)
    }

    static func probeAnswers() {
        let good = parseProbeLine("{\"ok\":true,\"host\":\"PC\",\"plan\":\"max\",\"tier\":\"default_claude_max_5x\","
            + "\"login_ends\":1799409560,\"s5h\":2.0,\"s5h_reset\":\"2026-12-14T00:59:59.927482+00:00\","
            + "\"week\":39.0,\"week_reset\":\"2026-12-14T23:59:59.927536+00:00\"}")
        check("probe line: a good answer", good?.ok == true)
        check("probe line: both percentages", good?.s5h == 2.0 && good?.week == 39.0)
        check("probe line: reset times in Unix time", good?.s5hReset == 1797209999 && good?.weekReset == 1797292799)
        check("probe line: sign-in end and plan", good?.loginEnds == 1799409560 && good?.plan == "Max 5x")
        check("probe line: no model limits", good?.models.isEmpty == true)

        let two = parseProbeLine("{\"ok\":true,\"week\":4.0,\"m1_name\":\"Fable\",\"m1\":12.5,"
            + "\"m1_reset\":\"2026-12-20T12:00:00+00:00\",\"m2_name\":\"Opus\",\"m2\":3}")
        check("probe line: two model limits", two?.models.count == 2 && two?.models[0].name == "Fable"
            && two?.models[0].pct == 12.5 && two?.models[0].reset == parseIsoTime("2026-12-20T12:00:00Z")
            && two?.models[1].name == "Opus" && two?.models[1].pct == 3)

        let noSession = parseProbeLine("{\"ok\":true,\"plan\":\"max\",\"week\":4.0,\"week_reset\":\"2026-12-20T11:59:59+00:00\"}")
        check("probe line: no 5-hour session open", noSession?.ok == true && noSession?.s5h == nil && noSession?.week == 4)
        let nullSession = parseProbeLine("{\"ok\":true,\"s5h\":null,\"week\":4}")
        check("probe line: null is no number", nullSession?.s5h == nil && nullSession?.week == 4)
        let noLogin = parseProbeLine("{\"ok\":false,\"host\":\"PC\",\"error\":\"NOLOGIN\"}")
        check("probe line: not signed in", noLogin?.ok == false && noLogin?.errCode == .noLogin)
        let net = parseProbeLine("{\"ok\": false, \"error\": \"NET timed out\"}")
        check("probe line: network error, spaces after the colons", net?.errCode == .net && net?.errText == "NET timed out")
        check("probe line: anything else is not an answer", parseProbeLine("not json") == nil && parseProbeLine("{\"a\":1}") == nil)
        check("probe output: the last answer line", lastJsonLine("banner\n{\"ok\":false}\nnoise {\"ok\":true,\"week\":1}\r\nmore")
            == "{\"ok\":true,\"week\":1}")
        check("probe output: ssh's own notices are skipped",
              sshReason("Warning: Permanently added 'x' (ED25519) to the list of known hosts.\r\n** note\nPermission denied (publickey).\n")
              == "Permission denied (publickey).")

        let local = parseProbeLine(LocalProbe.answerForTest())
        check("this Mac's own answer reads as a probe's", local?.ok == false && local?.errCode == .noLogin)

        check("time: the epoch", parseIsoTime("1970-01-01T00:00:00Z") == 0)
        check("time: an offset", parseIsoTime("2026-12-14T09:00:00+09:00") == parseIsoTime("2026-12-14T00:00:00+00:00"))
        check("time: a leap day, fractions and a negative offset", parseIsoTime("2024-02-29T12:00:00.5-03:00") == 1709218800)
        check("time: nonsense is 0", parseIsoTime("2026-13-01T00:00:00Z") == 0 && parseIsoTime("") == 0
            && parseIsoTime("2025-02-29T00:00:00Z") == 0 && parseIsoTime("2026-12-14T00:00:00Zjunk") == 0)

        check("plan: Team 5x", planLabel("team", "default_claude_max_5x") == "Team 5x")
        check("plan: Max 20x", planLabel("max", "default_claude_max_20x") == "Max 20x")
        check("plan: Pro, no multiplier", planLabel("pro", "default_claude_ai") == "Pro")
        check("plan: nothing known", planLabel(nil, nil) == "")

        check("system: Linux and macOS", detectOs("Linux\n") == .posix && detectOs("Darwin\r\n") == .posix)
        check("system: Windows", detectOs("\r\nMicrosoft Windows [Version 10.0.26100.4652]\r\n") == .windows)
        check("system: no answer", detectOs("") == .auto)

        check("ssh names: host names and addresses", sshNameValid("build-server.local", allowEmpty: false)
            && sshNameValid("192.0.2.21", allowEmpty: false) && sshNameValid("fe80::1%en0", allowEmpty: false))
        check("ssh names: options, spaces and separators are refused", !sshNameValid("-oProxyCommand=x", allowEmpty: false)
            && !sshNameValid("a b", allowEmpty: false) && !sshNameValid("a;b", allowEmpty: false)
            && !sshNameValid("", allowEmpty: false) && sshNameValid("", allowEmpty: true) && !sshNameValid("é", allowEmpty: false))

        var s = Source(name: "Server", kind: .ssh)
        s.host = "server.example"
        s.user = "alex"
        s.port = 2222
        s.key = "/tmp/faro-selftest/id_faro"
        let a = sshArguments(s, "python3 -") ?? []
        check("ssh command: options first, then --, the host and the command",
              a.suffix(3) == ["--", "server.example", "python3 -"] && a.contains("BatchMode=yes")
              && a.contains("2222") && a.contains("IdentitiesOnly=yes") && a.contains("alex"))
        s.host = "-oProxyCommand=evil"
        check("ssh command: an unsafe host makes none", sshArguments(s, "x") == nil)

        // the Windows probe on the command line: it fits, and decodes back to the probe's code
        let line = psProbeCommand ?? ""
        let b64 = line.components(separatedBy: " ").last ?? ""
        var back = ""
        if let d = Data(base64Encoded: b64), d.count % 2 == 0 {
            let units = stride(from: 0, to: d.count, by: 2).map { UInt16(d[$0]) | UInt16(d[$0 + 1]) << 8 }
            back = String(decoding: units, as: UTF16.self)
        }
        check("windows probe: one command line under 8191 characters", !line.isEmpty && line.utf8.count <= 8000)
        check("windows probe: the command line holds the probe without its comments",
              back.contains("[Console]::Out.WriteLine(($o | ConvertTo-Json -Compress))")
              && back.contains("api/oauth/usage") && !back.contains("\n#") && !back.hasPrefix("#"))
    }

    static func pings() {
        var p = PingPlan()
        p.workFrom = 9 * 60
        p.workTo = 18 * 60
        pingSuggest(&p)
        check("pings: suggested for 9 to 18 at 05:00, 10:01 and 15:03", p.at == [300, 601, 903])
        var (w, opens) = pingWindows(p, withPings: true)
        check("pings: each opens its window, from the full hour", w.count == 3 && w[0].start == 300 && w[1].start == 600
            && w[2].start == 900 && w[2].end == 1200 && opens == [0, 1, 2])
        check("pings: the minutes of each window in the working hours", w.map(\.work) == [60, 300, 180])
        check("pings: three fresh limits instead of two", pingFreshLimits(p, withPings: true) == 3
            && pingFreshLimits(p, withPings: false) == 2)
        check("pings: kept as text", pingTimesText(p) == "05:00 10:01 15:03")

        p.enabled = true
        p.days = 0x1F
        check("pings: the next one, later today", pingNext(p, weekday: 0, minute: 9 * 60).map { $0 == (601, 0) } == true)
        check("pings: after Friday's last one, Monday's first", pingNext(p, weekday: 4, minute: 16 * 60).map { $0 == (300, 3) } == true)
        check("pings: none on Saturday, so Monday's", pingNext(p, weekday: 5, minute: 3 * 60).map { $0 == (300, 2) } == true)
        var off = p
        off.enabled = false
        check("pings: none when they are off", pingNext(off, weekday: 0, minute: 0) == nil)

        // a Monday at 10:03 local time
        var dc = DateComponents()
        dc.year = 2026; dc.month = 12; dc.day = 14; dc.hour = 10; dc.minute = 3
        let monday = Calendar.current.date(from: dc)!
        check("pings: run on time, it belongs to 10:01", pingDue(p, now: monday) == 601)
        check("pings: run after the Mac slept, it is late",
              pingDue(p, now: monday.addingTimeInterval(30 * 60)) == nil)
        check("pings: on a day without pings, it is late", pingDue(p, now: monday.addingTimeInterval(5 * 86400)) == nil)

        var q = PingPlan()
        q.at = [5 * 60, 7 * 60]
        (w, opens) = pingWindows(q, withPings: true)
        check("pings: one inside an open window sends nothing", opens == [0, -1])
        q.at = [60, 22 * 60 + 30]
        (w, opens) = pingWindows(q, withPings: true)
        check("pings: the window of the evening before is still open after midnight", opens[0] == -1 && opens[1] >= 0)
        pingParseTimes(&q, "10:30, 10:30 25:00 01:00 junk")
        check("pings: read back sorted, without repeats or nonsense", q.at == [60, 630])

        let plist = PingAgent.plist(p, executable: "/Applications/Faro.app/Contents/MacOS/Faro")
        check("pings: the LaunchAgent has one entry per day and time",
              plist.components(separatedBy: "<key>Weekday</key>").count - 1 == 15
              && plist.contains("<key>Weekday</key><integer>1</integer><key>Hour</key><integer>5</integer><key>Minute</key><integer>0</integer>")
              && plist.contains("<key>Weekday</key><integer>5</integer><key>Hour</key><integer>15</integer><key>Minute</key><integer>3</integer>")
              && !plist.contains("<integer>6</integer><key>Hour") && plist.contains("<string>--ping</string>"))
        check("pings: the LaunchAgent is a property list",
              (try? PropertyListSerialization.propertyList(from: Data(plist.utf8), format: nil)) != nil)

        let log = PingLog.parse("2026-12-14 05:00 sent\n2026-12-14 10:01 open 15:00\n")
        check("pings: the log's last line", log?.when == "2026-12-14 10:01" && log?.what == .open && log?.detail == "15:00")
        check("pings: a ping the Mac slept through", PingLog.parse("2026-12-15 07:12 late 05:00\n")?.what == .late)
        check("pings: a failed one keeps its reason", PingLog.parse("2026-12-15 05:00 failed NOCLAUDE")?.detail == "NOCLAUDE")

        let (mw, mh) = layoutLargest(600, 400, 1920, 1080)
        check("windows: a third larger at most", mw == 810 && mh == 540)
        let (nw, nh) = layoutLargest(600, 900, 1366, 1000)
        check("windows: never past the screen", nw == 810 && nh == 1000)
        let (ow, oh) = layoutLargest(1500, 900, 1366, 768)
        check("windows: a screen smaller than the window gives all it has", ow == 1366 && oh == 768)
    }

    static func settings() {
        let json = "{\"lang\":2,\"interval\":7,\"opacity\":5,\"palette\":99,\"theme\":3,\"futureSetting\":true,"
            + "\"computers\":[{\"name\":\"A\",\"kind\":1,\"host\":\"a.example\",\"port\":0},{\"name\":\"\"},"
            + "{\"name\":\"B\",\"kind\":1}],\"pings\":{\"enabled\":true,\"at\":[903,300,300],\"days\":31}}"
        let c = try? JSONDecoder().decode(Config.self, from: Data(json.utf8))
        check("settings: read, with every value kept in range", c?.lang == .es && c?.interval == 5 && c?.opacity == 20
            && c?.palette == paletteCount - 1 && c?.theme == .sand)
        check("settings: a computer without a name or a host is dropped", c?.computers.map(\.name) == ["A"]
            && c?.computers.first?.port == 1)
        check("settings: the pings, tidied", c?.pings.at == [300, 903] && c?.pings.enabled == true)
        check("settings: an empty file is the defaults", (try? JSONDecoder().decode(Config.self, from: Data("{}".utf8)))?.computers.count == 1)
        if let c = c, let back = try? JSONEncoder().encode(c), let again = try? JSONDecoder().decode(Config.self, from: back) {
            check("settings: written and read back the same", again.computers == c.computers && again.pings == c.pings
                && again.theme == c.theme)
        } else { check("settings: written and read back the same", false) }
    }

    static func updates() {
        // real signatures of the same bytes by the author's two keys (the PC's and the Mac's)
        let data = Data(("0123456789abcdef0123456789abcdef0123456789abcdef0123456789ABCDEF  Vigia-Setup-9.9.9.exe\n"
            + "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff *Vigia_Manual_EN.pdf\n").utf8)
        let pc = "rEEKYRSXLO7VKbID/El7ZkFBh1uKIPNS38KopNSZ6DEm7knfIUjxch9kmv8xfREc6bLKka+bePFZ1BKzO+15ww=="
        let mac = "K8+3h6FgPjn2ZyH3HsLWof4obfKfyW00p3YKE9WQFoEF+umfN6/OMxMQNrQbc3XqkKrZSz3QexCBIZEMrdrvKg=="
        var changed = data
        changed[0] ^= 1

        check("versions compare as numbers", versionCmp("1.10.0", "1.9.9") > 0 && versionCmp("1.0.0", "1.0") == 0
            && versionCmp("1.9", "2.0") < 0)
        check("a newer tag, with or without its v", versionNewer("v1.1.0", "1.0.0") && versionNewer("1.0.1", "1.0.0")
            && !versionNewer("v1.0.0", "1.0.0") && !versionNewer("garbage", "1.0.0") && !versionNewer("v1..2", "1.0.0"))
        if signaturesAvailable {
            check("the author's signature: either key, exactly those bytes", releaseSigned(data, pc + "\n")
                && releaseSigned(data, mac) && !releaseSigned(changed, pc) && !releaseSigned(changed, mac))
            check("no signature, or nonsense, is refused", !releaseSigned(data, "") && !releaseSigned(data, nil)
                && !releaseSigned(data, "not base64!"))
        } else {
            print("skip  the author's signature (no CryptoKit on this system: checked by the Mac build)")
        }
        check("the file of a version", appAssetName("9.9.9") == "Faro-9.9.9-macOS.zip")
        let json = "{\"tag_name\": \"v1.1.0\", \"html_url\": \"https://example.org/r\", \"assets\": ["
            + "{\"name\": \"Faro-1.1.0-macOS.zip\", \"browser_download_url\": \"https://example.org/d\"}]}"
        let r = releaseParse(Data(json.utf8))
        check("a release from GitHub: its tag, page and files", r?.tag == "v1.1.0" && r?.version == "1.1.0"
            && r?.page == "https://example.org/r" && r?.assets["Faro-1.1.0-macOS.zip"] == "https://example.org/d"
            && r?.assets["other"] == nil)
        check("the version is a version", versionValid(FaroVersion.string))
    }

    /// The format specifiers of a text, in order.
    static func specifiers(_ s: String) -> [String] {
        var out: [String] = [], i = s.startIndex
        while let r = s.range(of: "%", range: i..<s.endIndex) {
            let rest = s[r.upperBound...]
            if rest.hasPrefix("@") { out.append("@") }
            else if rest.hasPrefix("ld") { out.append("ld") }
            else if rest.hasPrefix("%") { out.append("%") }
            i = rest.isEmpty ? s.endIndex : s.index(after: r.upperBound)
        }
        return out
    }

    static func texts() {
        var ok = true, same = true
        for l in Lang.allCases {
            for id in S.allCases {
                guard let t = Texts.table(l)[id], !t.isEmpty else { ok = false; print("      \(l) lacks \(id)"); continue }
                if specifiers(t) != specifiers(Texts.table(.en)[id] ?? "") { same = false; print("      \(l) \(id): formats differ") }
            }
        }
        check("every text exists in the three languages", ok)
        check("the formats agree in the three languages", same)
        let keep = Texts.lang
        Texts.lang = .es
        check("a text in Spanish, with its numbers", TR(.agoMin, 5) == "hace 5 min" && duration(90) == "1 h 30 min")
        Texts.lang = keep
    }

    public static func run() -> Int32 {
        fails = 0
        count = 0
        probeAnswers()
        pings()
        settings()
        updates()
        texts()
        print((fails > 0 ? "FAILED" : "PASSED") + ": \(fails) of \(count) checks failed")
        return Int32(fails)
    }
}
