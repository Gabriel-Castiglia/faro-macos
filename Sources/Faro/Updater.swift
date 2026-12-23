//
// Updater.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// New versions that install themselves. "Check for updates" in the menu, and once a day by
// itself when the user agreed to it. When GitHub has a newer release, one question (Update now /
// What's new / Later); then Faro-<version>-macOS.zip is downloaded with its signature (.sig, by
// one of the author's two keys). A file the signature does not validate is deleted and never
// opened. The app inside replaces this one (only when Faro can write to its folder), and the
// new one starts and says whether it worked.
//

import AppKit
import FaroCore

final class Updater {
    static let shared = Updater()
    private var busy = false
    private var timer: Timer?

    private var pendingFile: String { Config.directory + "/update-pending.txt" }

    func start() {
        afterUpdate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 60) { self.check(interactive: false) }
        let t = Timer(timeInterval: 3600, repeats: true) { _ in self.check(interactive: false) }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    /// The first start asks once whether Faro may look for new versions.
    func askOnce() {
        let a = App.shared
        guard !a.cfg.updatesAsked else { return }
        let r = ask(T(.firstUpdHead), T(.firstUpdBody), [T(.firstUpdYes), T(.firstUpdNo)])
        a.cfg.checkUpdates = r == 0
        a.cfg.updatesAsked = true
        a.save()
        SettingsWindow.shared?.refreshValues()
    }

    /// interactive: asked from the menu, so it says what it found; the daily check only speaks
    /// when there is a new version.
    func check(interactive: Bool) {
        let a = App.shared
        guard !busy else { return }
        if !interactive {
            let now = unixNow(), last = a.cfg.lastUpdateCheck
            guard a.cfg.checkUpdates, now - last >= 86400 || last > now else { return }
        }
        busy = true
        a.cfg.lastUpdateCheck = unixNow()       // even without network: one try a day
        a.save()
        if interactive { a.setStatus(T(.updChecking)) }
        DispatchQueue.global().async {
            let r = releaseLatest()
            DispatchQueue.main.async { self.checked(r, interactive: interactive) }
        }
    }

    private func finish(_ message: String?) {
        busy = false
        App.shared.setStatus(nil)
        if let m = message { showMessage(m) }
    }

    /// The app this copy runs from can be replaced: an .app in a folder this user can write to.
    private var replaceable: Bool {
        let b = Bundle.main.bundlePath
        return b.hasSuffix(".app") && FileManager.default.isWritableFile(atPath: (b as NSString).deletingLastPathComponent)
    }

    private func checked(_ result: Result<Release, Error>, interactive: Bool) {
        App.shared.setStatus(nil)
        switch result {
        case .failure(let e):
            finish(interactive ? TR(.updError, e.localizedDescription) : nil)
        case .success(let r):
            guard versionNewer(r.tag, FaroVersion.string) else {
                finish(interactive ? TR(.updUpToDate, FaroVersion.string) : nil)
                return
            }
            let zip = appAssetName(r.version)
            guard let zipURL = r.assets[zip], let sigURL = r.assets[zip + ".sig"], replaceable else {
                // "cannot write to its folder" only when that is the reason
                let text = TR(r.assets[zip] != nil && !replaceable ? .updPortable : .updAvailable, r.version, FaroVersion.string)
                if ask(text, "", [T(.updNotes), T(.updLater)]) == 0 { openURL(r.page) }
                finish(nil)
                return
            }
            switch ask(TR(.updAskHead, r.version), TR(.updAsk, FaroVersion.string), [T(.updNow), T(.updNotes), T(.updLater)]) {
            case 0: download(r.version, zipURL, sigURL)
            case 1: openURL(r.page); finish(nil)
            default: finish(nil)
            }
        }
    }

    private func failed(_ why: String) {
        try? FileManager.default.removeItem(atPath: pendingFile)
        finish(TR(.updFailed, why))
    }

    private func download(_ version: String, _ zipURL: String, _ sigURL: String) {
        App.shared.setStatus(TR(.updDownloading, version, "…"))
        DispatchQueue.global().async {
            // the signature first: without a valid one, nothing is installed
            guard case .success(let sigData) = httpGet(sigURL) else {
                DispatchQueue.main.async { self.failed(T(.updBadSig)) }
                return
            }
            let sig = String(decoding: sigData, as: UTF8.self)
            switch httpGet(zipURL, seconds: 600) {
            case .failure(let e): DispatchQueue.main.async { self.failed(e.localizedDescription) }
            case .success(let zip):
                guard releaseSigned(zip, sig) else { DispatchQueue.main.async { self.failed(T(.updBadSig)) }; return }
                DispatchQueue.main.async { App.shared.setStatus(T(.updInstalling)) }
                let done = self.install(version, zip)
                DispatchQueue.main.async {
                    switch done {
                    case .success(let mine): self.relaunch(mine)
                    case .failure(let e): self.failed(e.localizedDescription)
                    }
                }
            }
        }
    }

    /// Off the main thread: unpacks the signed file, checks that it holds Faro of that version,
    /// and puts it in place of this copy. Returns where this copy is.
    private func install(_ version: String, _ zip: Data) -> Result<URL, Error> {
        struct Why: LocalizedError { let errorDescription: String? }
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("faro-update-" + UUID().uuidString)
        defer { try? fm.removeItem(at: dir) }
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let file = dir.appendingPathComponent(appAssetName(version))
            try zip.write(to: file)
            let unpack = dir.appendingPathComponent("app")
            let r = runProgram("/usr/bin/ditto", ["-x", "-k", file.path, unpack.path], seconds: 120)
            guard r.status == 0 else { return .failure(Why(errorDescription: r.err)) }
            let newApp = unpack.appendingPathComponent("Faro.app")
            guard let info = NSDictionary(contentsOf: newApp.appendingPathComponent("Contents/Info.plist")),
                  info["CFBundleShortVersionString"] as? String == version,
                  info["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier else {
                return .failure(Why(errorDescription: T(.updBadSig)))
            }
            try? fm.createDirectory(atPath: Config.directory, withIntermediateDirectories: true)
            try version.write(toFile: pendingFile, atomically: true, encoding: .utf8)
            let mine = URL(fileURLWithPath: Bundle.main.bundlePath)
            _ = try fm.replaceItemAt(mine, withItemAt: newApp)
            return .success(mine)
        } catch {
            return .failure(error)
        }
    }

    /// The new Faro starts once this one has exited: started while this one still runs, it
    /// would find it running and quit at once (main.swift).
    private func relaunch(_ mine: URL) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; /usr/bin/open -n \"$0\"",
                       mine.path, String(getpid())]
        do { try p.run() } catch { failed(error.localizedDescription); return }
        NSApp.terminate(nil)
    }

    /// The Faro started after an update says whether the version it was going to install runs now.
    private func afterUpdate() {
        guard let want = try? String(contentsOfFile: pendingFile, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
        else { return }
        try? FileManager.default.removeItem(atPath: pendingFile)
        guard versionValid(want) else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            showMessage(versionCmp(FaroVersion.string, want) >= 0 ? TR(.updUpdated, FaroVersion.string)
                        : TR(.updNotInstalled, want, FaroVersion.string))
        }
    }
}
