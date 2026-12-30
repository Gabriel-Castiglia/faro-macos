//
// Reach.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 23, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// Telling a computer that is switched off from a way to it that is down. The computer is pinged
// from the last stop before it (this Mac, or the jump host ssh goes through), and so is the
// gateway on the route to it: only when the gateway answers and the computer does not is it off.
// When neither answers, there is no way to it for ssh.
//

import Foundation

/// Runs on the last stop before the computer `h` and prints "faro:host" when it answers a ping,
/// "faro:way" when the gateway does, and "faro:end".
func reachScript(_ h: String) -> String {
    """
    h='\(h)'
    if [ "$(uname)" = Darwin ]; then w=3000
    g=$(route -n get "$h" 2>/dev/null | sed -n 's/.*gateway: \\([0-9.]*\\)$/\\1/p')
    [ "$g" ] || g=$(route -n get default 2>/dev/null | sed -n 's/.*gateway: \\([0-9.]*\\)$/\\1/p')
    else w=3
    g=$(ip -4 route get "$h" 2>/dev/null | sed -n 's/.* via \\([0-9.]*\\).*/\\1/p')
    [ "$g" ] || g=$(ip -4 route show default 2>/dev/null | sed -n 's/.* via \\([0-9.]*\\).*/\\1/p' | sed -n 1p)
    fi
    ping -c 3 -W $w "$h" >/dev/null 2>&1 && echo faro:host
    [ "$g" ] && ping -c 3 -W $w "$g" >/dev/null 2>&1 && echo faro:way
    echo faro:end

    """
}

/// What the script above found out.
func parseReach(_ out: String) -> Reach {
    let l = out.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
    guard l.contains("faro:end") else { return .unknown }
    return l.contains("faro:host") ? .answers : l.contains("faro:way") ? .off : .noWay
}

/// The address ssh would connect to and the jump hosts on the way, from what `ssh -G` prints;
/// nil when it goes through a command of its own, which says nothing of the way.
func sshRoute(_ config: String) -> (host: String, jumps: [String])? {
    var host = "", jumps: [String] = []
    for l in config.split(whereSeparator: \.isNewline) {
        let w = l.split(separator: " ", maxSplits: 1).map(String.init)
        guard w.count == 2 else { continue }
        if w[0] == "hostname" { host = w[1] }
        else if w[0] == "proxycommand" && w[1] != "none" { return nil }
        else if w[0] == "proxyjump" && w[1] != "none" { jumps = w[1].split(separator: ",").map(String.init) }
    }
    guard sshNameValid(host, allowEmpty: false), jumps.allSatisfy({ sshNameValid($0, allowEmpty: false) }) else { return nil }
    return (host, jumps)
}

/// Failures a computer that is off would give: no answer in time, or no connection. A refusal
/// comes from a computer that is on.
public func mayBeOff(_ r: ProbeResult) -> Bool {
    if r.errCode == .timeout { return true }
    let t = r.errText.lowercased()
    return r.errCode == .ssh && !["denied", "refused", "verification", "resolve"].contains { t.contains($0) }
}

/// Pings the computer and the way to it. Blocks the calling thread for some seconds.
func checkReach(_ s: Source) -> Reach {
    guard let a = sshArguments(s, "true") else { return .unknown }
    let g = runProgram(sshPath, ["-G"] + a.filter { $0 != "-T" }.dropLast(), seconds: 10)
    guard g.status == 0, let route = sshRoute(g.out) else { return .unknown }
    let script = reachScript(route.host)
    guard let last = route.jumps.last else {
        return parseReach(runProgram("/bin/sh", ["-s"], input: script, seconds: 40).out)
    }
    var j = ["-T", "-o", "BatchMode=yes", "-o", "ConnectTimeout=15", "-o", "StrictHostKeyChecking=accept-new"]
    if route.jumps.count > 1 { j += ["-J", route.jumps.dropLast().joined(separator: ",")] }
    j += ["--", last.contains(":") ? "ssh://" + last : last, "sh -s"]
    return parseReach(runProgram(sshPath, j, input: script, seconds: 60).out)
}
