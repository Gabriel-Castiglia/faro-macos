//
// Config.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// The settings and the list of computers, kept in ~/Library/Application Support/Faro/faro.json
// (names, addresses, users, ports and the paths of key files; never a key, a password or a
// token). A value that is missing or out of range reads as its default, so an older or a
// hand-edited file still opens.
//

import Foundation
#if canImport(SystemConfiguration)
import SystemConfiguration
#endif

public enum Theme: Int, CaseIterable, Codable {
    case night = 0, ocean, paper, sand, retroDark, retroLight, contrastBlack, contrastWhite
}

public let paletteCount = 7                 // the theme's own colours, then six sets
public let iconKeys = ["night", "blue", "teal", "amber", "red", "purple"]
public let intervals = [1, 2, 5, 10, 15, 30, 60]
public let screenSizeMin = 50, screenSizeMax = 250

public struct Config: Codable {
    public var lang: Lang = Config.systemLanguage()
    public var interval = 5
    public var autoStart = true
    public var onTop = false
    public var everyScreen = false
    public var menuBarPercent = true
    public var checkUpdates = true
    public var updatesAsked = false
    public var theme: Theme = .night
    public var opacity = 0                  // the background's opacity in percent; 0: the theme's own
    public var palette = 0                  // the colour set for low, middle and high use; 0: the theme's
    public var icon = 1                     // blue
    public var lastUpdateCheck: Int64 = 0
    public var home = ""                   // the screen of the main widget (its key)
    public var places: [String: [Double]] = [:]   // where each copy was left: screen key -> [x, y] of its top left
    public var sizes: [String: Int] = [:]          // the widget's size on each screen: screen key -> percent
    public var computers: [Source] = [Source(name: Config.hostName())]
    public var pings = PingPlan()

    public init() {}

    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        func get<T: Decodable>(_ k: CodingKeys, _ def: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? def }
        let base = Config()
        lang = get(.lang, base.lang)
        interval = get(.interval, base.interval)
        if !intervals.contains(interval) { interval = 5 }
        autoStart = get(.autoStart, base.autoStart)
        onTop = get(.onTop, base.onTop)
        everyScreen = get(.everyScreen, base.everyScreen)
        menuBarPercent = get(.menuBarPercent, base.menuBarPercent)
        checkUpdates = get(.checkUpdates, base.checkUpdates)
        updatesAsked = get(.updatesAsked, base.updatesAsked)
        theme = get(.theme, base.theme)
        opacity = get(.opacity, 0)
        opacity = opacity == 0 ? 0 : min(max(opacity, 20), 100)
        palette = min(max(get(.palette, 0), 0), paletteCount - 1)
        icon = min(max(get(.icon, 1), 0), iconKeys.count - 1)
        lastUpdateCheck = get(.lastUpdateCheck, 0)
        home = get(.home, "")
        places = get(.places, [:]).filter { $0.value.count == 2 }
        sizes = get(.sizes, [:]).mapValues { min(max($0, screenSizeMin), screenSizeMax) }
        computers = get(.computers, base.computers).filter { !$0.name.isEmpty && ($0.kind == .local || !$0.host.isEmpty) }
        computers = computers.map { var s = $0; s.port = min(max(s.port, 1), 65535); return s }
        pings = get(.pings, PingPlan())
        pings.tidy()
    }

    // ------------------------------------------------------------------ where

    /// FARO_CONFIG_DIR, for the self-test and the pictures; otherwise Application Support.
    public static var directory: String {
        if let d = ProcessInfo.processInfo.environment["FARO_CONFIG_DIR"], !d.isEmpty { return d }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.path
            ?? NSHomeDirectory() + "/Library/Application Support"
        return base + "/Faro"
    }

    public static var file: String { directory + "/faro.json" }

    public static func load() -> Config {
        guard let d = FileManager.default.contents(atPath: file),
              let c = try? JSONDecoder().decode(Config.self, from: d) else { return Config() }
        return c
    }

    /// Everything, rewritten in one go, readable by this user only.
    public func save() {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let d = try? e.encode(self) else { return }
        let fm = FileManager.default
        try? fm.createDirectory(atPath: Config.directory, withIntermediateDirectories: true,
                                attributes: [.posixPermissions: 0o700])
        fm.createFile(atPath: Config.file, contents: d, attributes: [.posixPermissions: 0o600])
    }

    // ------------------------------------------------------------------ defaults

    /// The language of the system, for a first start.
    public static func systemLanguage() -> Lang {
        for l in Locale.preferredLanguages {
            if l.hasPrefix("ja") { return .ja }
            if l.hasPrefix("es") { return .es }
            if l.hasPrefix("en") { return .en }
        }
        return .en
    }

    /// The name of this computer as people know it: the local (Bonjour) host name, which macOS
    /// makes from the computer's name ("Ana's MacBook Air" -> "Anas-MacBook-Air"), or else the
    /// host name up to its first dot. Never ProcessInfo.hostName: it may ask the DNS and take
    /// seconds, and it is called while Faro starts.
    public static func hostName() -> String {
        var n = ""
        #if canImport(SystemConfiguration)
        if let s = SCDynamicStoreCopyLocalHostName(nil) { n = s as String }
        #endif
        if n.isEmpty { n = String(systemHostName().split(separator: ".").first ?? "") }
        return n.isEmpty ? "Mac" : String(n.prefix(63))
    }

    /// gethostname(), as the probe scripts report it (Python's socket.gethostname()).
    public static func systemHostName() -> String {
        var b = [CChar](repeating: 0, count: 256)
        guard gethostname(&b, b.count - 1) == 0 else { return "" }
        return String(cString: b)
    }

    // ------------------------------------------------------------------ sizes per screen

    /// The size of the widget on a screen, in percent; a screen never set is at 100.
    public func size(_ screenKey: String) -> Int { sizes[screenKey] ?? 100 }
}

/// A screen is known by its place on the desktop, "x_y_width_height", the same key under which
/// a copy's place and its size are kept.
public func screenKey(x: Double, y: Double, width: Double, height: Double) -> String {
    "\(Int(x.rounded()))_\(Int(y.rounded()))_\(Int(width.rounded()))_\(Int(height.rounded()))"
}
