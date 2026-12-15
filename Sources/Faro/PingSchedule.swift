//
// PingSchedule.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// The LaunchAgent of the session pings follows the plan: written again and loaded into the
// user's launchd, or unloaded and removed when nothing is to be sent.
//

import Foundation
import FaroCore

enum PingSchedule {
    static var domain: String { "gui/\(getuid())" }

    /// Status of apply when Faro runs from the copy Gatekeeper makes of an app opened where it
    /// was downloaded (App Translocation): that path is gone after a restart.
    static let translocated: Int32 = -2

    /// 0 when launchd accepted it; otherwise launchctl's status, or `translocated`.
    @discardableResult
    static func apply(_ p: PingPlan) -> Int32 {
        if App.shared.demo { return 0 }
        let path = PingAgent.plistPath
        let exe = Bundle.main.executablePath ?? CommandLine.arguments[0]
        if p.active && exe.contains("/AppTranslocation/") { return translocated }
        _ = runProgram("/bin/launchctl", ["bootout", domain + "/" + PingAgent.label], seconds: 20)
        guard p.active else {
            try? FileManager.default.removeItem(atPath: path)
            return 0
        }
        do {
            try FileManager.default.createDirectory(atPath: (path as NSString).deletingLastPathComponent,
                                                    withIntermediateDirectories: true)
            try PingAgent.plist(p, executable: exe).write(toFile: path, atomically: true, encoding: .utf8)
        } catch { return -1 }
        return runProgram("/bin/launchctl", ["bootstrap", domain, path], seconds: 20).status
    }

    static var exists: Bool {
        if App.shared.demo { return App.shared.cfg.pings.enabled }
        return FileManager.default.fileExists(atPath: PingAgent.plistPath)
    }
}
