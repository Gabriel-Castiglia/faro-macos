//
// SettingsWindow.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// The Settings window: the list of computers (add, edit, remove, order) and the general
// settings, each applied at once. Built in code with stack and grid views, so that the three
// languages lay themselves out; it can grow up to a third larger than its natural size.
//

import AppKit
import FaroCore

func label(_ s: String, wrap: Bool = false, small: Bool = false) -> NSTextField {
    let l = wrap ? NSTextField(wrappingLabelWithString: s) : NSTextField(labelWithString: s)
    if small { l.font = .systemFont(ofSize: NSFont.smallSystemFontSize); l.textColor = .secondaryLabelColor }
    if wrap { l.preferredMaxLayoutWidth = 520 }
    return l
}

func popup(_ items: [String], _ selected: Int, _ target: AnyObject, _ action: Selector) -> NSPopUpButton {
    let p = NSPopUpButton(frame: .zero, pullsDown: false)
    p.addItems(withTitles: items)
    p.selectItem(at: min(max(selected, 0), items.count - 1))
    p.target = target
    p.action = action
    return p
}

func check(_ title: String, _ on: Bool, _ target: AnyObject, _ action: Selector) -> NSButton {
    let b = NSButton(checkboxWithTitle: title, target: target, action: action)
    b.state = on ? .on : .off
    return b
}

func button(_ title: String, _ target: AnyObject, _ action: Selector) -> NSButton {
    NSButton(title: title, target: target, action: action)
}

/// A window can grow from its natural size up to a third larger, never past its screen. The
/// natural size is at least what its content asks for: built smaller (the days of the pings, a
/// long label in Japanese), the content would stick out past the left border.
func limitSize(_ w: NSWindow) {
    if let v = w.contentView {
        v.layoutSubtreeIfNeeded()
        let need = v.fittingSize, have = w.contentLayoutRect.size
        if need.width > have.width || need.height > have.height {
            w.setContentSize(NSSize(width: max(need.width, have.width), height: max(need.height, have.height)))
        }
    }
    w.layoutIfNeeded()
    let natural = w.frame.size
    let screen = (w.screen ?? NSScreen.main)?.visibleFrame.size ?? natural
    let (mw, mh) = layoutLargest(Int(natural.width), Int(natural.height), Int(screen.width), Int(screen.height))
    w.minSize = natural
    w.maxSize = NSSize(width: mw, height: mh)
}

final class SettingsWindow: NSObject, NSWindowDelegate, NSTableViewDataSource, NSTableViewDelegate {
    static var shared: SettingsWindow?

    let window: NSWindow
    private let table = NSTableView()
    private var list: [Source] { App.shared.sources }
    private var themePop: NSPopUpButton!
    private var screenPop: NSPopUpButton!
    private var sizePop: NSPopUpButton!
    private var updatesBox: NSButton!
    private var screens: [(key: String, name: String)] = []
    private let sizeSteps = [75, 90, 100, 110, 125, 150, 175, 200]     // as in the Linux and Windows versions
    private let opacitySteps = [0, 100, 90, 80, 70, 60, 50, 40, 30]

    static func show() {
        if shared == nil { shared = SettingsWindow() }
        App.shared.windowOpened()
        shared?.window.makeKeyAndOrderFront(nil)
    }

    /// The language changed: the window is built again in it.
    static func reopenIfOpen() {
        guard let s = shared, s.window.isVisible else { return }
        let frame = s.window.frame
        s.window.orderOut(nil)
        shared = SettingsWindow()
        shared?.window.setFrameTopLeftPoint(NSPoint(x: frame.minX, y: frame.maxY))
        shared?.window.makeKeyAndOrderFront(nil)
    }

    override init() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 640),
                          styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        super.init()
        window.title = T(.setTitle)
        window.isReleasedWhenClosed = false
        window.delegate = self
        build()
        window.center()
        limitSize(window)
    }

    private func build() {
        let a = App.shared

        // the computers
        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("c"))
        col.resizingMask = .autoresizingMask
        table.addTableColumn(col)
        table.headerView = nil
        table.dataSource = self
        table.delegate = self
        table.rowHeight = 34
        table.doubleAction = #selector(edit)
        table.target = self
        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 150).isActive = true
        let buttons = NSStackView(views: [button(T(.btnAdd), self, #selector(add)), button(T(.btnEdit), self, #selector(edit)),
                                          button(T(.btnRemove), self, #selector(remove)), button(T(.btnUp), self, #selector(up)),
                                          button(T(.btnDown), self, #selector(down))])

        // general
        themePop = popup([S.themeNight, .themeOcean, .themePaper, .themeSand, .themeRetroDark, .themeRetroLight,
                          .themeContrastBlack, .themeContrastWhite].map(T), a.cfg.theme.rawValue, self, #selector(theme))
        let langPop = popup([S.langNameEN, .langNameJA, .langNameES].map(T), a.cfg.lang.rawValue, self, #selector(language))
        let backNames = [T(.backTheme), T(.backSolid)] + opacitySteps.dropFirst(2).map { "\($0) %" }
        let backPop = popup(backNames, opacitySteps.firstIndex(of: a.cfg.opacity) ?? 0, self, #selector(back))
        let palPop = popup([T(.backTheme)] + [S.palGYR, .palBYR, .palBOR, .palCYM, .palTOP, .palPOR].map(T),
                           a.cfg.palette, self, #selector(colours))
        let intPop = popup(intervals.map { TR(.minutes, $0) }, intervals.firstIndex(of: a.cfg.interval) ?? 2, self,
                           #selector(interval))
        let iconPop = popup([S.iconNight, .iconBlue, .iconTeal, .iconAmber, .iconRed, .iconPurple].map(T), a.cfg.icon, self,
                            #selector(icon))
        screens = a.screensForSettings()
        screenPop = popup(screens.map(\.name), 0, self, #selector(screenChosen))
        sizePop = popup(sizeSteps.map { "\($0) %" }, sizeSteps.firstIndex(of: 100) ?? 0, self, #selector(size))
        screenChosen()

        let grid = NSGridView(views: [
            [label(T(.setLanguage)), langPop],
            [label(T(.setTheme)), themePop],
            [label(T(.setBack)), backPop],
            [label(T(.setPalette)), palPop],
            [label(T(.setInterval)), intPop],
            [label(T(.setIcon)), iconPop],
            [label(T(.setScreen)), NSStackView(views: [screenPop, label(T(.setSize)), sizePop])],
        ])
        grid.column(at: 0).xPlacement = .trailing
        grid.rowSpacing = 6

        updatesBox = check(T(.setUpdates), a.cfg.checkUpdates, self, #selector(updates))
        let checks = NSStackView(views: [
            check(T(.setAutoStart), a.cfg.autoStart, self, #selector(autoStart)),
            check(T(.setOnTop), a.cfg.onTop, self, #selector(onTop)),
            check(T(.setScreens), a.cfg.everyScreen, self, #selector(everyScreen)),
            check(T(.setMenuBar), a.cfg.menuBarPercent, self, #selector(menuBar)),
            updatesBox,
        ])
        checks.orientation = .vertical
        checks.alignment = .leading

        let tail = NSStackView(views: [button(T(.setPings), self, #selector(pings)),
                                       button(T(.menuResetPos), self, #selector(resetPos)),
                                       NSView(), button(T(.close), self, #selector(closeWindow))])
        let stack = NSStackView(views: [label(T(.setComputers)), scroll, buttons, label(T(.setOrderHint), small: true),
                                        NSBox.separator(), label(T(.setGeneral)), grid, checks,
                                        label(T(.setNote), wrap: true, small: true), tail])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 18, bottom: 16, right: 18)
        for v in [scroll, tail] { v.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -36).isActive = true }
        window.contentView = stack
    }

    func refreshList() { table.reloadData() }

    func refreshValues() {
        themePop.selectItem(at: App.shared.cfg.theme.rawValue)
        updatesBox.state = App.shared.cfg.checkUpdates ? .on : .off
    }

    // ------------------------------------------------------------------ the list

    func numberOfRows(in tableView: NSTableView) -> Int { list.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let s = list[row], u = App.shared.usage[row]
        let place = s.kind == .local ? T(.whereLocal) : (s.user.isEmpty ? "" : s.user + "@") + s.host
        let state = u.have ? TR(.listState, u.last.s5h.map { String(format: "%.0f %%", $0) } ?? "—",
                                u.last.week.map { String(format: "%.0f %%", $0) } ?? "—") : sourceStatus(u).text
        let v = NSStackView(views: [label(s.name), label(place + " · " + state, small: true)])
        v.orientation = .vertical
        v.alignment = .leading
        v.spacing = 1
        return v
    }

    private var selected: Int? { table.selectedRow >= 0 && table.selectedRow < list.count ? table.selectedRow : nil }

    @objc private func add() {
        EditorWindow.run(owner: window, source: nil) { s in App.shared.setSources(self.list + [s]); self.refreshList() }
    }

    @objc private func edit() {
        guard let i = selected else { return }
        EditorWindow.run(owner: window, source: list[i]) { s in
            var l = self.list
            l[i] = s
            App.shared.setSources(l)
            self.refreshList()
        }
    }

    @objc private func remove() {
        guard let i = selected else { return }
        let a = NSAlert()
        a.messageText = TR(.confirmRemove, list[i].name)
        a.addButton(withTitle: T(.btnRemove))
        a.addButton(withTitle: T(.btnCancel))
        a.beginSheetModal(for: window) { r in
            guard r == .alertFirstButtonReturn else { return }
            var l = self.list
            l.remove(at: i)
            App.shared.setSources(l)
            self.refreshList()
        }
    }

    private func move(_ by: Int) {
        guard let i = selected, i + by >= 0, i + by < list.count else { return }
        var l = list
        l.swapAt(i, i + by)
        App.shared.setSources(l)
        refreshList()
        table.selectRowIndexes([i + by], byExtendingSelection: false)
    }

    @objc private func up() { move(-1) }
    @objc private func down() { move(1) }

    // ------------------------------------------------------------------ general

    @objc private func theme(_ p: NSPopUpButton) { App.shared.setTheme(Theme(rawValue: p.indexOfSelectedItem) ?? .night) }
    @objc private func language(_ p: NSPopUpButton) { App.shared.setLanguage(Lang(rawValue: p.indexOfSelectedItem) ?? .en) }
    @objc private func back(_ p: NSPopUpButton) { App.shared.setOpacity(opacitySteps[p.indexOfSelectedItem]) }
    @objc private func colours(_ p: NSPopUpButton) { App.shared.setPalette(p.indexOfSelectedItem) }
    @objc private func icon(_ p: NSPopUpButton) { App.shared.setIconColour(p.indexOfSelectedItem) }

    @objc private func interval(_ p: NSPopUpButton) {
        App.shared.cfg.interval = intervals[p.indexOfSelectedItem]
        App.shared.save()
        App.shared.restartTimer()
    }

    @objc private func screenChosen() {
        guard screenPop.indexOfSelectedItem >= 0, screenPop.indexOfSelectedItem < screens.count else { return }
        let now = App.shared.cfg.size(screens[screenPop.indexOfSelectedItem].key)
        sizePop.selectItem(at: sizeSteps.firstIndex(of: now) ?? sizeSteps.firstIndex(of: 100) ?? 0)
    }

    @objc private func size(_ p: NSPopUpButton) {
        guard screenPop.indexOfSelectedItem >= 0, screenPop.indexOfSelectedItem < screens.count else { return }
        App.shared.setScreenSize(screens[screenPop.indexOfSelectedItem].key, sizeSteps[p.indexOfSelectedItem])
    }

    @objc private func autoStart(_ b: NSButton) {
        App.shared.cfg.autoStart = b.state == .on
        App.shared.save()
        App.shared.setAutoStart(App.shared.cfg.autoStart)
    }

    @objc private func onTop(_ b: NSButton) { App.shared.cfg.onTop = b.state == .on; App.shared.save(); App.shared.relayout() }

    @objc private func everyScreen(_ b: NSButton) {
        App.shared.cfg.everyScreen = b.state == .on
        App.shared.save()
        App.shared.syncScreens()
    }

    @objc private func menuBar(_ b: NSButton) { App.shared.cfg.menuBarPercent = b.state == .on; App.shared.save(); App.shared.relayout() }

    @objc private func updates(_ b: NSButton) {
        App.shared.cfg.checkUpdates = b.state == .on
        App.shared.cfg.updatesAsked = true
        App.shared.save()
    }

    @objc private func pings() { PingWindow.show(owner: window) }
    @objc private func resetPos() { App.shared.resetPosition() }
    @objc private func closeWindow() { window.performClose(nil) }

    func windowWillClose(_ notification: Notification) { App.shared.windowClosed() }
}

extension NSBox {
    static func separator() -> NSBox {
        let b = NSBox()
        b.boxType = .separator
        return b
    }
}

// ------------------------------------------------------------------ one computer

/// Adding or editing one computer, as a sheet over Settings. Test measures with what the window
/// holds now, before it is saved.
final class EditorWindow: NSObject {
    private static var current: EditorWindow?

    private let window: NSWindow
    private let owner: NSWindow
    private var source: Source
    private let done: (Source) -> Void
    private let name = NSTextField(), host = NSTextField(), user = NSTextField(), port = NSTextField(), key = NSTextField()
    private var local: NSButton!, ssh: NSButton!, system: NSPopUpButton!
    private let result = label("", wrap: true, small: true)
    private var sshViews: [NSView] = []

    /// For --picture --window=editor: the window of a computer, not shown and owned by no one.
    static func pictureWindow(source: Source) -> NSWindow {
        let w = NSWindow()
        current = EditorWindow(owner: w, source: source, done: { _ in })
        return current!.window
    }

    static func run(owner: NSWindow, source: Source?, done: @escaping (Source) -> Void) {
        current = EditorWindow(owner: owner, source: source, done: done)
        owner.beginSheet(current!.window)
    }

    private init(owner: NSWindow, source: Source?, done: @escaping (Source) -> Void) {
        self.owner = owner
        self.done = done
        self.source = source ?? Source(name: "", kind: .ssh)
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 420), styleMask: [.titled, .resizable],
                          backing: .buffered, defer: false)
        super.init()
        window.title = T(source == nil ? .edTitleAdd : .edTitleEdit)
        build()
        limitSize(window)
    }

    private func build() {
        let s = source
        name.stringValue = s.name
        host.stringValue = s.host
        user.stringValue = s.user
        port.stringValue = String(s.port)
        key.stringValue = s.key
        for f in [name, host, user, key] { f.widthAnchor.constraint(greaterThanOrEqualToConstant: 300).isActive = true }
        local = NSButton(radioButtonWithTitle: T(.edLocal), target: self, action: #selector(kindChanged))
        ssh = NSButton(radioButtonWithTitle: T(.edSSH), target: self, action: #selector(kindChanged))
        (s.kind == .local ? local : ssh).state = .on
        system = popup([T(.osAuto), T(.osWindows), T(.osPosix)], s.os.rawValue, self, #selector(nothing))
        let keyRow = NSStackView(views: [key, button(T(.edBrowse), self, #selector(browse))])
        let grid = NSGridView(views: [
            [label(T(.edHost)), host],
            [label(T(.edUser)), user],
            [label(T(.edPort)), port],
            [label(T(.edKey)), keyRow],
            [label(T(.edSystem)), system],
        ])
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        // the window's spare height goes below, not into the first row of the grid
        grid.setContentHuggingPriority(.defaultHigh, for: .vertical)
        let help = label(T(.edSSHHelp), wrap: true, small: true)
        sshViews = [grid, help]
        let ok = button(T(.btnOK), self, #selector(accept))
        ok.keyEquivalent = "\r"
        let cancel = button(T(.btnCancel), self, #selector(cancel))
        cancel.keyEquivalent = "\u{1b}"
        let tail = NSStackView(views: [button(T(.edTest), self, #selector(test)), NSView(), cancel, ok])
        let stack = NSStackView(views: [label(T(.edName)), name, label(T(.edWhere)), local, ssh, grid, help, result, tail])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 18, bottom: 16, right: 18)
        tail.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -36).isActive = true
        window.contentView = stack
        kindChanged()
    }

    @objc private func nothing() {}

    @objc private func kindChanged() {
        sshViews.forEach { $0.isHidden = local.state == .on }
    }

    @objc private func browse() {
        let p = NSOpenPanel()
        p.showsHiddenFiles = true
        p.directoryURL = URL(fileURLWithPath: NSHomeDirectory() + "/.ssh")
        p.beginSheetModal(for: window) { r in
            if r == .OK, let u = p.url { self.key.stringValue = u.path }
        }
    }

    /// What the window holds, or the reason it cannot be used.
    private func collect() -> Result<Source, Error> {
        struct Why: LocalizedError { let errorDescription: String? }
        var s = source
        s.name = name.stringValue.trimmingCharacters(in: .whitespaces)
        s.kind = local.state == .on ? .local : .ssh
        s.host = host.stringValue.trimmingCharacters(in: .whitespaces)
        s.user = user.stringValue.trimmingCharacters(in: .whitespaces)
        s.key = key.stringValue.trimmingCharacters(in: .whitespaces)
        s.os = SystemKind(rawValue: system.indexOfSelectedItem) ?? .auto
        if s.name.isEmpty { return .failure(Why(errorDescription: T(.edNeedName))) }
        if s.kind == .ssh {
            if s.host.isEmpty { return .failure(Why(errorDescription: T(.edNeedHost))) }
            guard let p = Int(port.stringValue.trimmingCharacters(in: .whitespaces)), (1...65535).contains(p) else {
                return .failure(Why(errorDescription: T(.edBadPort)))
            }
            s.port = p
            if !sshNameValid(s.host, allowEmpty: false) || !sshNameValid(s.user, allowEmpty: true) || s.key.contains("\"") {
                return .failure(Why(errorDescription: T(.edBadName)))
            }
        }
        if s.os != source.os || s.host != source.host { s.osFound = .auto }
        return .success(s)
    }

    @objc private func test() {
        switch collect() {
        case .failure(let e): result.stringValue = e.localizedDescription
        case .success(let s):
            result.stringValue = T(.edTesting)
            probeStart(s) { r in
                if r.ok {
                    let pct = r.s5h.map { String(format: "%.0f %%", $0) } ?? T(.noSession)
                    self.result.stringValue = TR(.edTestOK, r.plan.isEmpty ? s.name : r.plan, pct)
                } else {
                    self.result.stringValue = TR(.edTestFail, describeError(r.errCode, r.errText))
                }
            }
        }
    }

    @objc private func accept() {
        switch collect() {
        case .failure(let e): result.stringValue = e.localizedDescription
        case .success(let s):
            owner.endSheet(window)
            done(s)
            EditorWindow.current = nil
        }
    }

    @objc private func cancel() {
        owner.endSheet(window)
        EditorWindow.current = nil
    }
}
