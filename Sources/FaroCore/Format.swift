//
// Format.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// The texts of the widget built from the numbers: when a limit resets, how fresh a
// measurement is, why one failed, and the status line of each computer.
//

import Foundation

let loginWarnSeconds: Int64 = 3 * 86400     // the sign-in's end is announced three days ahead

/// A Unix time as local date and time in the interface's language: "Tue 15 09:00", or only
/// "09:00" when the day does not matter.
public func localWhen(_ t: Int64, withDay: Bool) -> String {
    let d = Date(timeIntervalSince1970: TimeInterval(t))
    // Gregorian, as in the other versions, whatever calendar the user chose (Hebrew, Islamic...)
    let c = Calendar(identifier: .gregorian).dateComponents([.weekday, .day, .month, .hour, .minute], from: d)
    let hm = String(format: "%02ld:%02ld", c.hour ?? 0, c.minute ?? 0)
    if !withDay { return hm }
    let days = T(.weekdays).split(separator: " ").map(String.init)
    let day = days.count == 7 ? days[((c.weekday ?? 2) + 5) % 7] : ""
    if Texts.lang == .ja { return "\(c.month ?? 1)/\(c.day ?? 1)(\(day)) \(hm)" }
    return "\(day) \(c.day ?? 1) \(hm)"
}

public func formatReset(_ t: Int64, weekly: Bool, now: Int64 = unixNow()) -> String {
    if t == 0 { return "" }
    if t <= now { return T(.resetPassed) }
    return TR(.resetsAt, localWhen(t, withDay: weekly || t - now > 20 * 3600))
}

public func ago(_ t: Int64, now: Int64 = unixNow()) -> String {
    let d = now - t
    if d < 60 { return T(.agoNow) }
    if d < 3600 { return TR(.agoMin, Int(d / 60)) }
    if d < 48 * 3600 { return TR(.agoHours, Int(d / 3600)) }
    return TR(.agoDays, Int(d / 86400))
}

public func describeError(_ e: ErrorCode, _ errText: String) -> String {
    let texts: [ErrorCode: S] = [.none: .errOther, .noLogin: .errNoLogin, .noClaude: .errNoClaude,
                                 .expired: .errExpired, .net: .errNet, .reply: .errReply, .ssh: .errSSH,
                                 .noSSH: .errNoSSH, .timeout: .errTimeout, .start: .errStart, .other: .errOther]
    let base = T(texts[e] ?? .errOther)
    // the probe's own words help where the short text cannot say enough
    if [.ssh, .other, .net].contains(e) && !errText.isEmpty { return base + " (" + errText + ")" }
    return base
}

public enum Severity: Int { case normal = 0, warning, error }

/// The status line of a computer and how it should look.
public func sourceStatus(_ u: Usage, now: Int64 = unixNow()) -> (text: String, severity: Severity) {
    if u.off && u.noSSH { return (u.have ? TR(.stNoSSH, ago(u.goodAt, now: now)) : T(.stNoSSHOnly), .normal) }
    if u.off { return (u.have ? TR(.stOff, ago(u.goodAt, now: now)) : T(.stOffOnly), .normal) }
    if !u.have {
        if u.busy { return (T(.stMeasuring), .normal) }
        if u.errCode != .none { return (TR(.stFailed, describeError(u.errCode, u.errText)), .error) }
        return (T(.stWaiting), .normal)
    }
    let a = ago(u.goodAt, now: now)
    if u.last.loginEnds != 0 && u.last.loginEnds - now < loginWarnSeconds {
        let ended = u.last.loginEnds <= now
        return (TR(ended ? .stLoginEnded : .stLoginEnds, localWhen(u.last.loginEnds, withDay: true)),
                ended ? .error : .warning)
    }
    if u.errCode != .none && u.failedAt >= u.goodAt {
        return (TR(.stStale, a, describeError(u.errCode, u.errText)), .warning)
    }
    return (TR(u.busy ? .stFreshBusy : .stFresh, a), .normal)
}

/// "1 h 30 min" or "5 h".
public func duration(_ minutes: Int) -> String {
    minutes % 60 == 0 ? TR(.durH, minutes / 60) : TR(.durHM, minutes / 60, minutes % 60)
}
