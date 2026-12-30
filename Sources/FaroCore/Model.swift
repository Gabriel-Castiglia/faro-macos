//
// Model.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// What the parts of the program share: the computers it measures, what one measurement said,
// and what the last measurements of a computer said.
//

import Foundation

public enum SourceKind: Int, Codable { case local = 0, ssh = 1 }
public enum SystemKind: Int, Codable { case auto = 0, windows = 1, posix = 2 }

public enum ErrorCode: Int {
    case none = 0, noLogin, noClaude, expired, net, reply, ssh, noSSH, timeout, start, other
}

/// One computer whose Claude account is shown: this one, or another one reached over SSH.
public struct Source: Codable, Equatable {
    public var id = Source.newId()          // stable while the program runs, so a late result finds its row
    public var name: String
    public var kind: SourceKind = .local
    public var host = ""
    public var user = ""
    public var key = ""
    public var port = 22
    public var os: SystemKind = .auto       // what the user chose
    public var osFound: SystemKind = .auto  // what .auto found out (.auto until then)

    enum CodingKeys: String, CodingKey { case name, kind, host, user, key, port, os }

    public init(name: String, kind: SourceKind = .local) {
        self.name = name
        self.kind = kind
    }

    /// The same settings (the id and what the session found out do not count).
    public static func == (a: Source, b: Source) -> Bool {
        a.name == b.name && a.kind == b.kind && a.host == b.host && a.user == b.user && a.key == b.key
            && a.port == b.port && a.os == b.os
    }

    /// A missing or unreadable value reads as its default.
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        func get<T: Decodable>(_ k: CodingKeys, _ def: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? def }
        name = String(get(.name, "").prefix(63))
        kind = get(.kind, .local)
        host = get(.host, "")
        user = get(.user, "")
        key = get(.key, "")
        port = get(.port, 22)
        os = get(.os, .auto)
    }

    private static var next = 1
    private static let lock = NSLock()
    public static func newId() -> Int {
        lock.lock(); defer { lock.unlock() }
        next += 1
        return next - 1
    }
}

/// The weekly limit of one model, when the plan has one.
public struct ModelLimit: Equatable {
    public var name: String
    public var pct: Double
    public var reset: Int64
}

/// The answer of one measurement. A failed one carries errCode and the probe's own words.
public struct ProbeResult {
    public var id = 0
    public var ok = false
    public var osFound: SystemKind = .auto
    public var s5h: Double?
    public var week: Double?
    public var s5hReset: Int64 = 0
    public var weekReset: Int64 = 0
    public var loginEnds: Int64 = 0
    public var models: [ModelLimit] = []
    public var plan = ""
    public var off = false                  // "off":true, numbers kept for a computer that is switched off
    public var noSSH = false                // "no_ssh":true, off only because ssh has no way to it
    public var measuredAt: Int64 = 0        // "measured": when the numbers were taken; 0 = just now
    public var errCode: ErrorCode = .none
    public var errText = ""
    public var reach: Reach = .unknown      // what a failure says of the computer itself
    public init() {}
}

/// Whether a computer that could not be measured is there: it answered something, it is off (it
/// does not answer a ping and the way to it does), the way to it is down, or nothing can be said.
public enum Reach { case unknown, answers, off, noWay }

/// Failures in a row before a computer is pinged to tell whether it is off.
public let failuresBeforePing = 3

/// What the last measurements of one computer said. A failed measurement keeps the last good
/// numbers and only records why it failed and when.
public struct Usage {
    public var have = false                 // at least one good measurement
    public var busy = false                 // a measurement is running
    public var last = ProbeResult()         // the last good answer
    public var off = false                  // the computer is switched off, as far as can be told
    public var noSSH = false                // shown as off only because ssh has no way to it
    public var fails = 0                    // failed measurements in a row
    public var goodAt: Int64 = 0
    public var failedAt: Int64 = 0
    public var errCode: ErrorCode = .none
    public var errText = ""
    public init() {}

    /// Takes in the answer of a measurement.
    public mutating func take(_ r: ProbeResult, at t: Int64) {
        busy = false
        if r.ok {
            have = true
            last = r
            off = r.off
            noSSH = r.off && r.noSSH
            fails = 0
            // an answer kept by another computer says when it was taken; never later than now
            goodAt = r.measuredAt > 0 ? min(r.measuredAt, t) : t
            errCode = .none
            errText = ""
        } else {
            failedAt = t
            fails += 1
            // a computer known to be off stays so when the way to it goes down too
            if r.reach == .noWay {
                if !off { noSSH = true }
                off = true
            } else if r.reach != .unknown {
                off = r.reach == .off
                noSSH = false
            }
            errCode = r.errCode == .none ? .other : r.errCode
            errText = r.errText
        }
    }
}

public func unixNow() -> Int64 { Int64(Date().timeIntervalSince1970) }

/// The demo computers of --demo and --picture: no real names or numbers.
public func demoSources() -> (sources: [Source], usage: [Usage]) {
    let names = ["Studio-Mac", "Build-Server", "Laptop"]
    let plans = ["Max 5x", "Max 20x", "Pro"]
    let s5h: [Double] = [18, 64, 91], week: [Double] = [42, 23, 77]
    let t = unixNow()
    var src: [Source] = [], use: [Usage] = []
    for i in 0..<3 {
        var s = Source(name: names[i], kind: i == 0 ? .local : .ssh)
        if i > 0 {
            s.host = i == 1 ? "build-server.example" : "laptop.example"
            s.user = "alex"
        }
        var u = Usage()
        u.have = true
        u.last.ok = true
        u.last.s5h = s5h[i]
        u.last.week = week[i]
        u.last.s5hReset = t + 3600 * Int64(i + 1)
        u.last.weekReset = t + 86400 * Int64(i + 2)
        u.last.plan = plans[i]
        if i < 2 { u.last.models = [ModelLimit(name: "Fable", pct: i == 1 ? 12 : 31, reset: u.last.weekReset)] }
        if i == 2 { u.last.loginEnds = t + 2 * 86400 }
        u.goodAt = t - 60 * Int64(i * 2)
        src.append(s)
        use.append(u)
    }
    return (src, use)
}
