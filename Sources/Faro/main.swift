//
// main.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// The command line, then the app. The options that need no window (--version, --selftest,
// --ping, --probe, --picture) run and exit without starting AppKit's event loop.
//

import AppKit
import FaroCore

var cfg = Config.load()
var demo = false, settings = false, picture: String?, pictureWindow: String?
var optionsGiven = false                // --lang, --theme, --opacity or --colours

for arg in CommandLine.arguments.dropFirst() {
    func value(_ name: String) -> String? { arg.hasPrefix(name + "=") ? String(arg.dropFirst(name.count + 1)) : nil }
    if arg == "--version" { print("Faro " + FaroVersion.string); exit(0) }
    if arg == "--selftest" { exit(SelfTest.run()) }
    if arg == "--ping" {
        let once = CommandLine.arguments.lazy.compactMap { $0.hasPrefix("--once=") ? Int64($0.dropFirst(7)) : nil }.first
        exit(runPing(cfg.pings, once: once, executable: Bundle.main.executablePath ?? CommandLine.arguments[0]))
    }
    if arg == "--probe" { print(LocalProbe.answer()); exit(0) }
    if arg == "--demo" { demo = true }
    if arg == "--settings" { settings = true }
    if let v = value("--picture") { picture = v; demo = true }
    if let v = value("--window") { pictureWindow = v }
    if let v = value("--lang") { cfg.lang = ["en": Lang.en, "ja": .ja, "es": .es][v] ?? cfg.lang; optionsGiven = true }
    if let v = value("--theme") {
        let names = ["night", "ocean", "paper", "sand", "retro-dark", "retro-light", "contrast-black", "contrast-white"]
        if let k = names.firstIndex(of: v) { cfg.theme = Theme(rawValue: k) ?? cfg.theme; optionsGiven = true }
    }
    if let v = value("--opacity"), let n = Int(v) { cfg.opacity = n == 0 ? 0 : min(max(n, 20), 100); optionsGiven = true }
    if let v = value("--colours"), let n = Int(v) { cfg.palette = min(max(n, 0), paletteCount - 1); optionsGiven = true }
}
// the options of the command line are kept; without them the file is left as it is, so that one
// Faro could not read (a typo made by hand) is not replaced by the defaults
if !demo && optionsGiven { cfg.save() }

let app = App.shared
app.cfg = cfg
app.demo = demo
app.openSettingsAtStart = settings
Texts.lang = cfg.lang

if let path = picture { exit(Picture.write(path, window: pictureWindow) ? 0 : 1) }

// one Faro at a time (a demo may run beside it)
if !demo, let id = Bundle.main.bundleIdentifier,
   NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: { $0 != .current }) {
    // the Faro already running shows its widget (or Settings, for --settings)
    DistributedNotificationCenter.default().postNotificationName(settings ? App.settingsRequest : App.showRequest,
                                                                 object: nil, userInfo: nil, deliverImmediately: true)
    exit(0)
}

// writing to a program that has already quit (runProgram) must fail with EPIPE, not end Faro
signal(SIGPIPE, SIG_IGN)

let nsApp = NSApplication.shared
nsApp.delegate = app
nsApp.run()
