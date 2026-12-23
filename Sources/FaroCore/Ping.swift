//
// Ping.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// Session pings: a one-word message to Claude at set times, so that the 5-hour windows of the
// plan start when the user wants them to and reset inside working hours. The plan (days, times,
// working hours) is kept in the settings; a LaunchAgent of the user runs "Faro --ping" at those
// times. A ping first measures this computer and sends nothing when a window is already open,
// so two computers on the same account never spend a message twice. launchd runs a job missed
// while the Mac slept as soon as it wakes: such a ping is not sent, since it would open the
// window at the wrong hour.
//

import Foundation

public let dayMinutes = 1440
public let windowMinutes = 300          // the 5-hour session of the plan
public let maxPings = 6
let lateMinutes = 10                    // a ping run later than this after its time is not sent

/// When to send a ping: the days (bit 0 Monday ... bit 6 Sunday), the times as minutes of the
/// day, sorted, and the working hours they are meant for.
public struct PingPlan: Codable, Equatable {
    public var enabled = false
    public var days = 0x1F
    public var at: [Int] = []
    public var workFrom = 9 * 60
    public var workTo = 18 * 60
    public init() {}

    enum CodingKeys: String, CodingKey { case enabled, days, at, workFrom, workTo }

    /// A missing or unreadable value reads as its default.
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        func get<T: Decodable>(_ k: CodingKeys, _ def: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? def }
        enabled = get(.enabled, false)
        days = get(.days, 0x1F) & 0x7F
        at = get(.at, [])
        workFrom = get(.workFrom, 9 * 60)
        workTo = get(.workTo, 18 * 60)
    }

    /// Sorted, without repeats, each a minute of the day, at most maxPings.
    public mutating func tidy() {
        at = Array(Set(at.map { (($0 % dayMinutes) + dayMinutes) % dayMinutes })).sorted()
        if at.count > maxPings { at = Array(at.prefix(maxPings)) }
        workFrom = min(max(workFrom, 0), dayMinutes - 15)
        workTo = min(max(workTo, workFrom + 15), dayMinutes)
    }

    public var active: Bool { enabled && !at.isEmpty && days != 0 }
}

/// One 5-hour window of a day, in minutes from that day's midnight (the end may pass the next one).
public struct PingWindow: Equatable {
    public var start: Int
    public var end: Int
    public var ping: Int                // the ping that opens it; -1: the user's own first message
    public var work: Int                // minutes of it inside the working hours
}

public enum PingOutcome { case sent, open, failed, late }

/// Minutes of [a, b) that fall inside the working hours of any day.
func workOverlap(_ p: PingPlan, _ a: Int, _ b: Int) -> Int {
    var sum = 0
    for day in -1...1 {
        let lo = p.workFrom + day * dayMinutes, hi = p.workTo + day * dayMinutes
        let s = max(a, lo), e = min(b, hi)
        if e > s { sum += e - s }
    }
    return sum
}

/// A day like any other, minute by minute: a ping, or the user's own first message at any time
/// of the working hours, opens a window when none is open; Claude counts a window from the minute
/// of the message that opens it. The day before is followed first, since one of its windows
/// may still be open after midnight; a ping a few minutes after the user's message counts as
/// the one that opens the window. Returns today's windows, and opens[i] the window ping i
/// opens, or -1 when it finds one already open. withPings false shows the day without them.
public func pingWindows(_ p: PingPlan, withPings: Bool) -> (windows: [PingWindow], opens: [Int]) {
    var win: [PingWindow] = [], opens = [Int](repeating: -1, count: p.at.count)
    var openUntil = Int.min
    for t in -dayMinutes..<dayMinutes {
        let m = t < 0 ? t + dayMinutes : t
        var ping = withPings ? (p.at.lastIndex(of: m) ?? -1) : -1
        if ping < 0 && !(m >= p.workFrom && m < p.workTo) { continue }
        if t < openUntil { continue }
        let start = t
        openUntil = start + windowMinutes
        // a ping a few minutes later opens nearly the same window: it is the ping's, which still
        // opens it on a day the user sends nothing at that time
        if ping < 0 && withPings {
            ping = p.at.firstIndex { $0 > m && $0 <= m + lateMinutes } ?? -1
        }
        if t < 0 { continue }
        win.append(PingWindow(start: start, end: start + windowMinutes, ping: ping,
                              work: workOverlap(p, start, start + windowMinutes)))
        if ping >= 0 { opens[ping] = win.count - 1 }
    }
    return (win, opens)
}

/// How many fresh limits the working hours see in a day, with the pings or without them.
public func pingFreshLimits(_ p: PingPlan, withPings: Bool) -> Int {
    pingWindows(p, withPings: withPings).windows.filter { $0.work > 0 }.count
}

/// The next ping after `minute` of `weekday` (0 Monday): its minute of the day and how many
/// days ahead (0 today); nil when none is planned.
public func pingNext(_ p: PingPlan, weekday: Int, minute: Int) -> (minute: Int, inDays: Int)? {
    guard p.active else { return nil }
    for ahead in 0...7 where p.days & (1 << ((weekday + ahead) % 7)) != 0 {
        if let m = p.at.first(where: { ahead > 0 || $0 > minute }) { return (m, ahead) }
    }
    return nil
}

/// The pings that make the most of the working hours: the first window ends one hour into
/// them, and each next ping follows the reset by a minute or more (the clocks of the computer
/// and of Claude need not agree to the second).
public func pingSuggest(_ p: inout PingPlan) {
    var t = p.workFrom - p.workFrom % 60 + 60 - windowMinutes, k = 0
    p.at = []
    while p.at.count < maxPings && (p.at.isEmpty || t < p.workTo) {
        p.at.append(t + (k > 0 ? 2 * k - 1 : 0))
        t += windowMinutes
        k += 1
    }
    p.tidy()
}

public func hhmm(_ m: Int) -> String { String(format: "%02ld:%02ld", m / 60, m % 60) }

/// The times as "05:00 10:01 15:03".
public func pingTimesText(_ p: PingPlan) -> String { p.at.map(hhmm).joined(separator: " ") }

/// Reads "05:00, 10:01 15:03" back; anything that is not a time is left out.
public func pingParseTimes(_ p: inout PingPlan, _ text: String) {
    p.at = []
    for part in text.split(whereSeparator: { $0 == " " || $0 == "," }) where p.at.count < maxPings {
        let hm = part.split(separator: ":")
        if hm.count == 2, let h = Int(hm[0]), let m = Int(hm[1]), (0..<24).contains(h), (0..<60).contains(m) {
            p.at.append(h * 60 + m)
        }
    }
    p.tidy()
}

/// Monday-first weekday (0 ... 6) and minute of the day of a date, on this computer's clock.
public func weekdayMinute(_ d: Date) -> (weekday: Int, minute: Int) {
    let c = Calendar.current.dateComponents([.weekday, .hour, .minute], from: d)
    return (((c.weekday ?? 2) + 5) % 7, (c.hour ?? 0) * 60 + (c.minute ?? 0))
}

/// Minutes of [t0, t1), counted from `minute` of `weekday`, that fall in the working hours of a
/// day of the plan.
func planWork(_ p: PingPlan, _ weekday: Int, _ minute: Int, _ t0: Int, _ t1: Int) -> Int {
    var sum = 0
    for t in t0..<t1 {
        let at = minute + t, m = at % dayMinutes, d = (weekday + at / dayMinutes) % 7
        if p.days & (1 << d) != 0 && m >= p.workFrom && m < p.workTo { sum += 1 }
    }
    return sum
}

/// The windows that open in the day that follows `minute` of `weekday`, with no window open at
/// its start: a ping of the plan opens one, and so does the user's own first message at any
/// minute of the working hours (here only on the days of the plan); Claude counts a window from
/// the minute of the message that opens it. extra adds a ping at the first minute. Returns how
/// many of them reach the working hours.
func freshAhead(_ p: PingPlan, _ weekday: Int, _ minute: Int, extra: Bool) -> Int {
    var openUntil = 0, count = 0
    for t in 0..<dayMinutes where t >= openUntil {
        let at = minute + t, m = at % dayMinutes, d = (weekday + at / dayMinutes) % 7
        var opens = t == 0 && extra
        if p.days & (1 << d) != 0 && (p.at.contains(m) || (m >= p.workFrom && m < p.workTo)) { opens = true }
        if !opens { continue }
        openUntil = t + windowMinutes
        if planWork(p, weekday, minute, t, openUntil) > 0 { count += 1 }
    }
    return count
}

/// Whether one more ping at `minute` of `weekday` (0 Monday), with no window open then, gives
/// the day that follows more fresh limits in the working hours than the plan alone.
public func pingRetryHelps(_ p: PingPlan, weekday: Int, minute: Int) -> Bool {
    guard p.active else { return false }
    return freshAhead(p, weekday, minute, extra: true) > freshAhead(p, weekday, minute, extra: false)
}

/// The badge on the widget: "ping 15:03", "ping Mon 05:00" or "ping off".
public func pingBadge(_ p: PingPlan, now: Date = Date()) -> String {
    let (wd, m) = weekdayMinute(now)
    guard let next = pingNext(p, weekday: wd, minute: m) else { return T(.pingBadgeOff) }
    // the short names of the reset times ("mié 16"), not those of the day boxes ("Mié")
    let days = T(.weekdays).split(separator: " ").map(String.init)
    let day = days.count == 7 ? days[(wd + next.inDays) % 7] : ""
    let when = next.inDays > 0 ? day + " " + hhmm(next.minute) : hhmm(next.minute)
    return TR(.pingBadge, when)
}

/// The planned time this ping belongs to: the latest one of today, at or before now, if it
/// was at most lateMinutes ago. nil: the Mac slept through it (launchd runs it on waking).
public func pingDue(_ p: PingPlan, now: Date) -> Int? {
    let (wd, m) = weekdayMinute(now)
    guard p.days & (1 << wd) != 0 else { return nil }
    guard let t = p.at.last(where: { $0 <= m }), m - t <= lateMinutes else { return nil }
    return t
}

// ------------------------------------------------------------------ launchd

public enum PingAgent {
    public static let label = "io.github.gabriel-castiglia.faro.pings"
    /// The one extra ping an open window leaves: an agent of its own, for one day and time.
    public static let onceLabel = label + ".once"

    public static var plistPath: String { path(label) }
    public static var oncePath: String { path(onceLabel) }

    static func path(_ label: String) -> String {
        FileManager.default.homeDirectoryForCurrentUser.path + "/Library/LaunchAgents/" + label + ".plist"
    }

    static var domain: String { "gui/\(getuid())" }

    /// The LaunchAgent of the extra ping: the month, day, hour and minute of `at`, and that time
    /// as an argument, so a run launchd makes late, on waking, can tell.
    public static func oncePlist(at: Date, executable: String) -> String {
        let c = Calendar.current.dateComponents([.month, .day, .hour, .minute], from: at)
        let exe = executable.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <!-- Faro: one extra session ping, written by Faro; the next ping removes it -->
        <plist version="1.0">
        <dict>
        \t<key>Label</key><string>\(onceLabel)</string>
        \t<key>ProgramArguments</key><array><string>\(exe)</string><string>--ping</string><string>--once=\(Int(at.timeIntervalSince1970))</string></array>
        \t<key>StartCalendarInterval</key>
        \t<dict><key>Month</key><integer>\(c.month ?? 1)</integer><key>Day</key><integer>\(c.day ?? 1)</integer><key>Hour</key><integer>\(c.hour ?? 0)</integer><key>Minute</key><integer>\(c.minute ?? 0)</integer></dict>
        \t<key>ProcessType</key><string>Background</string>
        </dict>
        </plist>

        """
    }

    /// Leaves the extra ping for `at`; true when launchd took it.
    public static func addOnce(at: Date, executable: String) -> Bool {
        dropOnce()
        do { try oncePlist(at: at, executable: executable).write(toFile: oncePath, atomically: true, encoding: .utf8) }
        catch { return false }
        return runProgram("/bin/launchctl", ["bootstrap", domain, oncePath], seconds: 20).status == 0
    }

    /// Removes the extra ping, if there is one. Its own run only deletes the file: unloading a
    /// job stops its process, and launchd forgets it at the next sign-in anyway.
    public static func dropOnce(running: Bool = false) {
        guard FileManager.default.fileExists(atPath: oncePath) || !running else { return }
        if !running { _ = runProgram("/bin/launchctl", ["bootout", domain + "/" + onceLabel], seconds: 20) }
        try? FileManager.default.removeItem(atPath: oncePath)
    }

    /// The LaunchAgent: one calendar entry per time and day (launchd counts the days from
    /// Sunday, 0).
    public static func plist(_ p: PingPlan, executable: String) -> String {
        var entries = ""
        for d in 0..<7 where p.days & (1 << d) != 0 {
            for t in p.at {
                entries += "\t\t<dict><key>Weekday</key><integer>\((d + 1) % 7)</integer>"
                entries += "<key>Hour</key><integer>\(t / 60)</integer>"
                entries += "<key>Minute</key><integer>\(t % 60)</integer></dict>\n"
            }
        }
        let exe = executable.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <!-- Faro session pings: written by Faro, change them in its Settings -->
        <plist version="1.0">
        <dict>
        \t<key>Label</key><string>\(label)</string>
        \t<key>ProgramArguments</key><array><string>\(exe)</string><string>--ping</string></array>
        \t<key>StartCalendarInterval</key>
        \t<array>
        \(entries)\t</array>
        \t<key>ProcessType</key><string>Background</string>
        </dict>
        </plist>

        """
    }
}

// ------------------------------------------------------------------ the log

public enum PingLog {
    static let keep = 32 * 1024         // the log is cut back to its newest part past twice this

    public static var path: String { Config.directory + "/pings.log" }

    /// One line per ping: "2026-12-14 10:01 sent", "... open 15:00" (a window was already open
    /// until then), "... open 08:10 retry 08:11" (and one more ping was left for 08:11),
    /// "... late 05:00" (the Mac slept through that time) or "... failed <reason>".
    public static func write(_ what: String, now: Date = Date()) {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        var old = (try? String(contentsOfFile: path, encoding: .utf8)) ?? ""
        if old.utf8.count > 2 * keep, let cut = old.utf8.index(old.utf8.endIndex, offsetBy: -keep, limitedBy: old.utf8.startIndex) {
            let tail = String(old[cut...])
            old = tail.firstIndex(of: "\n").map { String(tail[tail.index(after: $0)...]) } ?? ""
        }
        try? FileManager.default.createDirectory(atPath: Config.directory, withIntermediateDirectories: true)
        try? (old + f.string(from: now) + " " + what + "\n").write(toFile: path, atomically: true, encoding: .utf8)
    }

    /// The last line, as the Settings show it; nil when no ping has run yet.
    public static func last() -> (when: String, what: PingOutcome, detail: String, retry: String)? {
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return nil }
        return parse(text)
    }

    /// retry: the time of the extra ping an open window left, or empty.
    public static func parse(_ text: String) -> (when: String, what: PingOutcome, detail: String, retry: String)? {
        guard let line = text.split(separator: "\n").last(where: { $0.count > 17 }) else { return nil }
        let when = String(line.prefix(16)), rest = String(line.dropFirst(17))
        let what: PingOutcome = rest.hasPrefix("sent") ? .sent : rest.hasPrefix("open") ? .open
            : rest.hasPrefix("late") ? .late : .failed
        var detail = rest.firstIndex(of: " ").map { String(rest[rest.index(after: $0)...]) } ?? "", retry = ""
        if what == .open, let r = detail.range(of: " retry ") {
            retry = String(detail[r.upperBound...])
            detail = String(detail[..<r.lowerBound])
        }
        return (when, what, detail, retry)
    }
}

// ------------------------------------------------------------------ Faro --ping

/// Run by launchd: measures this computer, and sends the message only when no window is open.
/// once: the time of the extra ping this run is, when it is one. Returns the exit status.
public func runPing(_ plan: PingPlan, now: Date = Date(), once: Int64? = nil, executable: String? = nil) -> Int32 {
    PingAgent.dropOnce(running: once != nil)    // this is it, or a ping of the plan came first
    if let t = once {
        if now.timeIntervalSince1970 - TimeInterval(t) > TimeInterval(lateMinutes * 60) {
            PingLog.write("late " + hhmm(weekdayMinute(Date(timeIntervalSince1970: TimeInterval(t))).minute))
            return 0
        }
    } else if plan.enabled, !plan.at.isEmpty, pingDue(plan, now: now) == nil {
        let (wd, m) = weekdayMinute(now)
        let missed = plan.days & (1 << wd) != 0 ? plan.at.last(where: { $0 <= m }) : nil
        PingLog.write("late " + (missed.map(hhmm) ?? "--:--"))
        return 0
    }
    let r = probeMeasure(Source(name: "local"))
    if r.ok, r.s5h != nil, r.s5hReset > unixNow() + 60 {
        // the reset is reported a fraction before the minute; always 24-hour, whatever the
        // user's clock setting (a DateFormatter would follow it)
        let end = Date(timeIntervalSince1970: TimeInterval(r.s5hReset + 1))
        let (_, until) = weekdayMinute(end)
        var what = "open " + hhmm(until)
        // the extra ping, at the start of the minute after the reset
        let second = Calendar.current.component(.second, from: end)
        let again = end.addingTimeInterval(TimeInterval(60 - second))
        let (wd, m) = weekdayMinute(again)
        if pingRetryHelps(plan, weekday: wd, minute: m), let exe = executable,
           PingAgent.addOnce(at: again, executable: exe) {
            what += " retry " + hhmm(m)
        }
        PingLog.write(what)
        return 0
    }
    guard let claude = findClaude() else { PingLog.write("failed NOCLAUDE"); return 1 }
    let res = runProgram(claude, ["-p", "hi", "--model", "haiku"], seconds: 180,
                         directory: FileManager.default.homeDirectoryForCurrentUser.path)
    if res.status == 0 { PingLog.write("sent"); return 0 }
    let why = res.status == 124 ? "TIMEOUT" : res.status < 0 ? "START"
        : (res.out + res.err).replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
    PingLog.write("failed " + (why.isEmpty ? "EXIT" : String(why.prefix(250))))
    return 1
}
