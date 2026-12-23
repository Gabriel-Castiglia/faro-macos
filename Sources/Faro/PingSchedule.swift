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
        let status = runProgram("/bin/launchctl", ["bootstrap", domain, path], seconds: 20).status
        if status == 0 { UserDefaults.standard.set(binaryStamp(exe), forKey: stampKey) }
        return status
    }

    /// launchd ties a loaded agent to the code signature of the program it starts. An update
    /// replaces Faro with a build signed again (ad hoc), and the agent loaded for the old one is
    /// refused by the kernel at its hour (Launch Constraint Violation): no ping is sent and
    /// nothing says so. At every start, if this build is not the one that loaded the agents,
    /// they are loaded again.
    static func refreshAfterUpdate(_ p: PingPlan) {
        if App.shared.demo || !exists { return }
        let exe = Bundle.main.executablePath ?? CommandLine.arguments[0]
        if exe.contains("/AppTranslocation/") { return }
        if UserDefaults.standard.string(forKey: stampKey) == binaryStamp(exe) { return }
        var ok = apply(p) == 0
        if FileManager.default.fileExists(atPath: PingAgent.oncePath) {
            _ = runProgram("/bin/launchctl", ["bootout", domain + "/" + PingAgent.onceLabel], seconds: 20)
            ok = runProgram("/bin/launchctl", ["bootstrap", domain, PingAgent.oncePath], seconds: 20).status == 0 && ok
        }
        if !ok { UserDefaults.standard.removeObject(forKey: stampKey) }   // tried again at the next start
    }

    private static let stampKey = "pingAgentsLoadedFor"

    /// Version, size and date of the program: they change with every build installed.
    static func binaryStamp(_ exe: String) -> String {
        let a = try? FileManager.default.attributesOfItem(atPath: exe)
        let size = (a?[.size] as? NSNumber)?.int64Value ?? 0
        let date = (a?[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        return "\(FaroVersion.string) \(size) \(Int64(date))"
    }

    static var exists: Bool {
        if App.shared.demo { return App.shared.cfg.pings.enabled }
        return FileManager.default.fileExists(atPath: PingAgent.plistPath)
    }
}
