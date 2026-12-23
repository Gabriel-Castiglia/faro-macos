//
// App.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// The program while it runs: the settings, what each computer last said, the widget (one
// window, or one on each screen), the icon in the menu bar, the timers that measure, and the
// menu that the right click and the menu bar icon share. Faro has no Dock icon; it shows one
// while one of its windows (Settings, Session pings, About) is open.
//

import AppKit
import FaroCore
import ServiceManagement

final class App: NSObject, NSApplicationDelegate {
    static let shared = App()

    var cfg = Config()
    var sources: [Source] = []
    var usage: [Usage] = []
    var statusText = ""
    var demo = false
    var openSettingsAtStart = false

    private var panels: [WidgetPanel] = []
    private var statusItem: NSStatusItem?
    private var timer: Timer?
    private var minuteTimer: Timer?
    private var hidden = false

    var look: Palette { palette(theme: cfg.theme, colours: cfg.palette, opacity: cfg.opacity) }

    // ------------------------------------------------------------------ start

    func applicationDidFinishLaunching(_ n: Notification) {
        NSApp.setActivationPolicy(.accessory)
        Texts.lang = cfg.lang
        if demo {
            let d = demoSources()
            sources = d.sources
            usage = d.usage
            cfg.pings.enabled = true
            cfg.pings.days = 0x1F
            pingSuggest(&cfg.pings)
        } else {
            sources = cfg.computers
            usage = LastAnswers.load(sources)
            setAutoStart(cfg.autoStart)
            PingSchedule.refreshAfterUpdate(cfg.pings)
        }
        applyIcon()
        makeStatusItem()
        syncScreens()
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        restartTimer()
        // .common: the timers also run while a menu or an alert is open
        let minute = Timer(timeInterval: 30, repeats: true) { [weak self] _ in self?.relayout() }
        RunLoop.main.add(minute, forMode: .common)
        minuteTimer = minute
        measureAll()
        if !demo {
            // a second Faro started while this one runs asks it to show itself, and quits (main.swift)
            let dc = DistributedNotificationCenter.default()
            dc.addObserver(self, selector: #selector(showWidget), name: App.showRequest, object: nil)
            dc.addObserver(self, selector: #selector(menuSettings), name: App.settingsRequest, object: nil)
            Updater.shared.start()
            if !cfg.updatesAsked { DispatchQueue.main.asyncAfter(deadline: .now() + 2) { Updater.shared.askOnce() } }
        }
        if openSettingsAtStart { openSettings() }
    }

    static let showRequest = Notification.Name("io.github.gabriel-castiglia.faro.show")
    static let settingsRequest = Notification.Name("io.github.gabriel-castiglia.faro.settings")

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// Clicking Faro in Finder or Launchpad while it runs shows the widget again.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWidget()
        return false
    }

    func save() {
        guard !demo else { return }
        cfg.computers = sources
        cfg.save()
    }

    // ------------------------------------------------------------------ measuring

    func measureAll() {
        guard !demo else { return }
        for i in sources.indices { measure(i) }
        relayout()
    }

    private func measure(_ i: Int) {
        guard !usage[i].busy else { return }
        usage[i].busy = true
        probeStart(sources[i], fails: usage[i].fails) { [weak self] r in self?.took(r) }
    }

    private func took(_ r: ProbeResult) {
        guard let i = sources.firstIndex(where: { $0.id == r.id }) else { return }
        if r.osFound != .auto { sources[i].osFound = r.osFound }
        usage[i].take(r, at: unixNow())
        LastAnswers.save(sources, usage)
        if !r.ok && usage[i].fails < failuresBeforePing && mayBeOff(r) {
            // the tries that tell whether it is off come one minute apart, not one interval
            DispatchQueue.main.asyncAfter(deadline: .now() + 60) { [weak self] in
                guard let self, let k = self.sources.firstIndex(where: { $0.id == r.id }), self.usage[k].fails > 0 else { return }
                self.measure(k)
                self.relayout()
            }
        }
        relayout()
        SettingsWindow.shared?.refreshList()
    }

    func restartTimer() {
        timer?.invalidate()
        let t = Timer(timeInterval: TimeInterval(cfg.interval * 60), repeats: true) { [weak self] _ in self?.measureAll() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    /// The list changed in Settings: keep what is known of the computers that stayed.
    func setSources(_ list: [Source]) {
        var old: [Int: Usage] = [:]
        for (s, u) in zip(sources, usage) { old[s.id] = u }
        sources = list
        usage = list.map { old[$0.id] ?? Usage() }
        save()
        measureAll()
    }

    func setStatus(_ s: String?) {
        statusText = s ?? ""
        relayout()
    }

    // ------------------------------------------------------------------ the widget

    private func screenKeyOf(_ s: NSScreen) -> String {
        let f = s.frame
        return screenKey(x: f.minX, y: f.minY, width: f.width, height: f.height)
    }

    /// The screen of the main widget: the one it was left on, if it is still there.
    private func homeScreen() -> NSScreen? {
        NSScreen.screens.first { screenKeyOf($0) == cfg.home } ?? NSScreen.main ?? NSScreen.screens.first
    }

    /// One window on the home screen, or one on every screen.
    func syncScreens() {
        let wanted = cfg.everyScreen ? NSScreen.screens : [homeScreen()].compactMap { $0 }
        let keys = wanted.map(screenKeyOf)
        panels.filter { !keys.contains($0.screenKeyText) }.forEach { $0.orderOut(nil) }
        panels = panels.filter { keys.contains($0.screenKeyText) }
        for (screen, key) in zip(wanted, keys) where !panels.contains(where: { $0.screenKeyText == key }) {
            let p = WidgetPanel()
            p.screenKeyText = key
            panels.append(p)
            place(p, on: screen)
        }
        relayout()
    }

    @objc private func screensChanged() { syncScreens() }

    private func size(of p: WidgetPanel) -> NSSize {
        let z = CGFloat(cfg.size(p.screenKeyText)) / 100
        return NSSize(width: (Metrics.width * z).rounded(.up),
                      height: (Metrics.height(usage, status: statusText) * z).rounded(.up))
    }

    /// Where the copy of that screen was left, or near the top right corner.
    private func place(_ p: WidgetPanel, on screen: NSScreen) {
        let sz = size(of: p), v = screen.visibleFrame
        var top = NSPoint(x: v.maxX - sz.width - 24, y: v.maxY - 24)
        if let xy = cfg.places[p.screenKeyText] { top = NSPoint(x: xy[0], y: xy[1]) }
        // never out of sight: at least a corner of the header stays on the screen
        top.x = min(max(top.x, v.minX - sz.width + 80), v.maxX - 80)
        top.y = min(max(top.y, v.minY + 40), v.maxY)
        p.setFrame(NSRect(x: top.x, y: top.y - sz.height, width: sz.width, height: sz.height), display: false)
    }

    /// Size, level and drawing of every copy follow the settings.
    func relayout() {
        for p in panels {
            let sz = size(of: p)
            var f = p.frame
            let top = f.maxY
            f.size = sz
            f.origin.y = top - sz.height
            p.setFrame(f, display: false)
            p.view.zoom = CGFloat(cfg.size(p.screenKeyText)) / 100
            p.view.frame = NSRect(origin: .zero, size: sz)
            // on the desktop, just above its icons: on every desktop Space and never over an app
            // in full screen, whose Space has no desktop (a window of the normal level that joins
            // every Space shows there too, measured on macOS 27). Kept above: floating, on the
            // Space it is on, so that it does not follow into full screen either.
            p.level = cfg.onTop ? .floating : NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
            p.collectionBehavior = cfg.onTop ? [.stationary, .ignoresCycle] : [.canJoinAllSpaces, .stationary, .ignoresCycle]
            p.view.needsDisplay = true
            // only a copy not on screen yet: orderFront would also raise it above the other
            // windows on every redraw, even with "keep above other windows" off
            if !hidden && !p.isVisible { p.orderFront(nil) }
        }
        updateStatusItem()
    }

    /// A copy was dragged: its place is kept under the screen it now stands on.
    func widgetMoved(_ p: WidgetPanel) {
        guard let s = p.screen ?? NSScreen.screens.first(where: { $0.frame.contains(p.frame.origin) }) else { return }
        let key = screenKeyOf(s)
        if !cfg.everyScreen {
            cfg.home = key
            p.screenKeyText = key
        }
        cfg.places[p.screenKeyText] = [Double(p.frame.minX), Double(p.frame.maxY)]
        save()
        relayout()
    }

    func resetPosition() {
        cfg.places = [:]
        for p in panels {
            if let s = NSScreen.screens.first(where: { screenKeyOf($0) == p.screenKeyText }) ?? homeScreen() { place(p, on: s) }
        }
        save()
        showWidget()
    }

    func hideWidget() {
        hidden = true
        panels.forEach { $0.orderOut(nil) }
    }

    @objc func showWidget() {
        hidden = false
        relayout()
    }

    /// The size of the widget on the screen with that key, in percent; every copy redraws at once.
    func setScreenSize(_ key: String, _ percent: Int) {
        cfg.sizes[key] = min(max(percent, screenSizeMin), screenSizeMax)
        save()
        relayout()
    }

    /// The screens as Settings lists them: the widget's own first.
    func screensForSettings() -> [(key: String, name: String)] {
        var list = NSScreen.screens.map { (key: screenKeyOf($0), name: $0.localizedName) }
        if let home = homeScreen().map(screenKeyOf), let k = list.firstIndex(where: { $0.key == home }) {
            list.insert(list.remove(at: k), at: 0)
        }
        return list
    }

    // ------------------------------------------------------------------ the menu bar

    private func makeStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let img = NSImage(systemSymbolName: "light.beacon.max", accessibilityDescription: "Faro")
            ?? NSImage(systemSymbolName: "gauge.medium", accessibilityDescription: "Faro")
        img?.isTemplate = true
        item.button?.image = img
        item.button?.imagePosition = .imageLeading
        item.menu = buildMenu(withShow: true)
        statusItem = item
        updateStatusItem()
    }

    /// The session of the first computer beside the icon, when chosen in Settings.
    private func updateStatusItem() {
        guard let b = statusItem?.button else { return }
        if cfg.menuBarPercent, let u = usage.first, u.have, let s = u.last.s5h { b.title = String(format: " %.0f%%", s) }
        else { b.title = "" }
        statusItem?.menu = buildMenu(withShow: true)
    }

    // ------------------------------------------------------------------ the menu

    private func item(_ title: String, _ action: Selector, tag: Int = 0, on: Bool = false) -> NSMenuItem {
        let m = NSMenuItem(title: title, action: action, keyEquivalent: "")
        m.target = self
        m.tag = tag
        m.state = on ? .on : .off
        return m
    }

    func buildMenu(withShow: Bool) -> NSMenu {
        let m = NSMenu()
        if withShow { m.addItem(item(T(.menuShow), #selector(showWidget))) }
        m.addItem(item(T(.menuRefresh), #selector(menuRefresh)))
        m.addItem(item(T(.menuSettings), #selector(menuSettings)))
        m.addItem(item(T(.setPings), #selector(menuPings)))
        m.addItem(.separator())
        let themeNames: [S] = [.themeNight, .themeOcean, .themePaper, .themeSand, .themeRetroDark, .themeRetroLight,
                               .themeContrastBlack, .themeContrastWhite]
        let tm = NSMenu()
        for (k, s) in themeNames.enumerated() { tm.addItem(item(T(s), #selector(menuTheme(_:)), tag: k, on: cfg.theme.rawValue == k)) }
        let ti = NSMenuItem(title: T(.menuTheme), action: nil, keyEquivalent: "")
        ti.submenu = tm
        m.addItem(ti)
        let im = NSMenu()
        for (k, s) in [S.iconNight, .iconBlue, .iconTeal, .iconAmber, .iconRed, .iconPurple].enumerated() {
            im.addItem(item(T(s), #selector(menuIcon(_:)), tag: k, on: cfg.icon == k))
        }
        let ii = NSMenuItem(title: T(.setIcon).trimmingCharacters(in: CharacterSet(charactersIn: ":：")), action: nil, keyEquivalent: "")
        ii.submenu = im
        m.addItem(ii)
        let lm = NSMenu()
        for (k, s) in [S.langNameEN, .langNameJA, .langNameES].enumerated() {
            lm.addItem(item(T(s), #selector(menuLang(_:)), tag: k, on: cfg.lang.rawValue == k))
        }
        let li = NSMenuItem(title: T(.menuLang), action: nil, keyEquivalent: "")
        li.submenu = lm
        m.addItem(li)
        m.addItem(item(T(.menuResetPos), #selector(menuResetPos)))
        m.addItem(.separator())
        m.addItem(item(T(.menuUpdates), #selector(menuUpdates)))
        m.addItem(item(T(.menuAbout), #selector(menuAbout)))
        m.addItem(.separator())
        m.addItem(item(T(.menuExit), #selector(menuQuit)))
        return m
    }

    @objc private func menuRefresh() { measureAll() }
    @objc private func menuSettings() { openSettings() }
    @objc private func menuPings() { openPings() }
    @objc private func menuTheme(_ m: NSMenuItem) { setTheme(Theme(rawValue: m.tag) ?? .night) }
    @objc private func menuLang(_ m: NSMenuItem) { setLanguage(Lang(rawValue: m.tag) ?? .en) }
    @objc private func menuIcon(_ m: NSMenuItem) { setIconColour(m.tag) }
    @objc private func menuResetPos() { resetPosition() }
    @objc private func menuUpdates() { Updater.shared.check(interactive: true) }
    @objc private func menuAbout() { showAbout() }
    @objc private func menuQuit() { NSApp.terminate(nil) }

    func button(_ h: Hit) {
        switch h {
        case .refresh: measureAll()
        case .settings: openSettings()
        case .hide: hideWidget()
        case .close: NSApp.terminate(nil)
        case .pings: openPings()
        case .none: break
        }
    }

    // ------------------------------------------------------------------ settings that apply at once

    func setTheme(_ t: Theme) { cfg.theme = t; save(); relayout(); SettingsWindow.shared?.refreshValues() }
    func setOpacity(_ p: Int) { cfg.opacity = p; save(); relayout() }
    func setPalette(_ p: Int) { cfg.palette = p; save(); relayout() }
    func setIconColour(_ c: Int) { cfg.icon = c; save(); applyIcon() }

    func setLanguage(_ l: Lang) {
        cfg.lang = l
        Texts.lang = l
        save()
        relayout()
        SettingsWindow.reopenIfOpen()
        PingWindow.reopenIfOpen()
    }

    /// The icon of the chosen colour, for the Dock (while a window is open), About and the alerts.
    func applyIcon() {
        let name = "faro-" + iconKeys[min(max(cfg.icon, 0), iconKeys.count - 1)]
        if let url = Bundle.main.url(forResource: name, withExtension: "png"), let img = NSImage(contentsOf: url) {
            NSApp.applicationIconImage = img
        }
    }

    /// Starting with the session is a login item of the app itself.
    func setAutoStart(_ on: Bool) {
        guard !demo, Bundle.main.bundlePath.hasSuffix(".app") else { return }
        do {
            if on && SMAppService.mainApp.status != .enabled { try SMAppService.mainApp.register() }
            if !on && SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("Faro: login item: %@", error.localizedDescription)
        }
    }

    // ------------------------------------------------------------------ windows

    /// Faro shows in the Dock and the app switcher while one of its windows is open.
    func windowOpened() {
        NSApp.setActivationPolicy(.regular)
        applyIcon()
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowClosed() {
        DispatchQueue.main.async {
            let open = NSApp.windows.contains { $0.isVisible && !($0 is WidgetPanel) && $0.className != "NSStatusBarWindow" }
            if !open { NSApp.setActivationPolicy(.accessory) }
        }
    }

    func openSettings() { SettingsWindow.show() }

    func openPings() {
        PingWindow.show(owner: nil)
    }

    func showAbout() {
        windowOpened()
        let a = NSAlert()
        a.messageText = "Faro " + FaroVersion.string
        a.informativeText = TR(.aboutBody, "https://" + FaroVersion.repoPage)
        a.addButton(withTitle: T(.close))
        a.runModal()
        windowClosed()
    }
}

// ------------------------------------------------------------------ small dialogs

/// A message with one button.
func showMessage(_ text: String) {
    App.shared.windowOpened()
    let a = NSAlert()
    a.messageText = text
    a.addButton(withTitle: T(.btnOK))
    a.runModal()
    App.shared.windowClosed()
}

/// A question: the buttons from the default one on; the answer is the index pressed.
func ask(_ head: String, _ body: String, _ buttons: [String]) -> Int {
    App.shared.windowOpened()
    let a = NSAlert()
    a.messageText = head
    a.informativeText = body
    for b in buttons { a.addButton(withTitle: b) }
    let r = a.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
    App.shared.windowClosed()
    return r
}

func openURL(_ s: String) {
    if let u = URL(string: s) { NSWorkspace.shared.open(u) }
}
