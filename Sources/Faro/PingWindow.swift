//
// PingWindow.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// The Session pings window: on or off, the days, the working hours, up to six times, and a
// clock of the day (midnight at the top) with the working hours as a green band, the 5-hour
// windows inside it and a red hand for now. A dot moves its ping in steps of five minutes, an
// end of the band moves the hours, and a double click adds a ping. OK keeps the plan and
// writes the LaunchAgent.
//

import AppKit
import FaroCore

final class PingWindow: NSObject, NSWindowDelegate, NSTableViewDataSource, NSTableViewDelegate {
    private static var current: PingWindow?

    let window: NSWindow
    var plan: PingPlan
    private let clock = ClockView()
    private let table = NSTableView()
    private var onBox: NSButton!
    private var dayBoxes: [NSButton] = []
    private let from = NSTextField(), to = NSTextField(), time = NSTextField()
    private let state = label("", wrap: true, small: true)

    static func show(owner: NSWindow?) {
        if current == nil { current = PingWindow() }
        App.shared.windowOpened()
        current?.window.makeKeyAndOrderFront(nil)
    }

    /// The language changed: the window is built again in it, with the plan as it was being edited.
    static func reopenIfOpen() {
        guard let old = current, old.window.isVisible else { return }
        let frame = old.window.frame
        old.window.delegate = nil           // not a close: Faro stays out of the Dock only once all are closed
        old.window.orderOut(nil)
        current = PingWindow(plan: old.plan)
        current?.window.setFrame(frame, display: false)
        current?.window.makeKeyAndOrderFront(nil)
    }

    init(plan editing: PingPlan? = nil) {
        plan = editing ?? App.shared.cfg.pings
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 560), styleMask: [.titled, .closable, .resizable],
                          backing: .buffered, defer: false)
        super.init()
        window.title = T(.pingTitle)
        window.isReleasedWhenClosed = false
        window.delegate = self
        if plan.at.isEmpty { pingSuggest(&plan) }
        build()
        window.center()
        limitSize(window)
    }

    private func build() {
        onBox = check(T(.pingOn), plan.enabled, self, #selector(changed))
        let names: [S] = [.dayMon, .dayTue, .dayWed, .dayThu, .dayFri, .daySat, .daySun]
        dayBoxes = names.enumerated().map { k, s in check(T(s), plan.days & (1 << k) != 0, self, #selector(changed)) }
        from.stringValue = hhmm(plan.workFrom)
        to.stringValue = hhmm(plan.workTo)
        for f in [from, to, time] {
            f.widthAnchor.constraint(equalToConstant: 64).isActive = true
            f.target = self
            f.action = #selector(changed)
        }
        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("p"))
        table.addTableColumn(col)
        table.headerView = nil
        table.dataSource = self
        table.delegate = self
        table.rowHeight = 34
        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        scroll.widthAnchor.constraint(equalToConstant: 330).isActive = true
        scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 200).isActive = true
        clock.owner = self
        clock.widthAnchor.constraint(equalToConstant: 340).isActive = true
        clock.heightAnchor.constraint(equalToConstant: 340).isActive = true

        let left = NSStackView(views: [
            NSStackView(views: [label(T(.pingDays))] + dayBoxes),
            NSStackView(views: [label(T(.pingHours)), from, label(T(.pingTo)), to]),
            label(T(.pingTimes)), scroll,
            NSStackView(views: [time, button(T(.pingAdd), self, #selector(addTime)), button(T(.btnRemove), self, #selector(removeTime)),
                                button(T(.pingSuggest), self, #selector(suggest))]),
        ])
        left.orientation = .vertical
        left.alignment = .leading
        let middle = NSStackView(views: [left, clock])
        middle.alignment = .top
        let ok = button(T(.btnOK), self, #selector(accept))
        ok.keyEquivalent = "\r"
        let cancel = button(T(.btnCancel), self, #selector(cancel))
        cancel.keyEquivalent = "\u{1b}"
        let tail = NSStackView(views: [NSView(), cancel, ok])
        let stack = NSStackView(views: [onBox, middle, label(T(.pingHelp), wrap: true, small: true), state, tail])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 18, bottom: 16, right: 18)
        tail.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -36).isActive = true
        window.contentView = stack
        refresh()
    }

    /// The list, the clock and the line about the schedule and the last ping.
    func refresh() {
        table.reloadData()
        clock.needsDisplay = true
        var lines = [T(PingSchedule.exists ? .pingTaskOn : .pingTaskOff)]
        if let l = PingLog.last() {
            switch l.what {
            case .sent: lines.append(TR(.pingLastSent, l.when))
            case .open: lines.append(l.retry.isEmpty ? TR(.pingLastOpen, l.when, l.detail)
                                     : TR(.pingLastRetry, l.when, l.detail, l.retry))
            case .late: lines.append(TR(.pingLastLate, l.when, l.detail))
            case .failed: lines.append(TR(.pingLastFail, l.when, l.detail))
            }
        } else { lines.append(T(.pingNone)) }
        state.stringValue = lines.joined(separator: " ")
    }

    private func parseTime(_ s: String) -> Int? {
        var p = PingPlan()
        pingParseTimes(&p, s)
        return p.at.first
    }

    @objc private func changed() {
        plan.enabled = onBox.state == .on
        plan.days = dayBoxes.enumerated().reduce(0) { $0 | ($1.element.state == .on ? 1 << $1.offset : 0) }
        if let f = parseTime(from.stringValue) { plan.workFrom = f }
        if let t = parseTime(to.stringValue) { plan.workTo = t == 0 ? dayMinutes : t }
        plan.tidy()
        refresh()
    }

    func setPlan(_ p: PingPlan) {
        plan = p
        plan.tidy()
        from.stringValue = hhmm(plan.workFrom)
        to.stringValue = hhmm(plan.workTo % dayMinutes)
        refresh()
    }

    @objc private func addTime() {
        guard let t = parseTime(time.stringValue), plan.at.count < maxPings else { return }
        plan.at.append(t)
        plan.tidy()
        refresh()
    }

    @objc private func removeTime() {
        guard table.selectedRow >= 0 && table.selectedRow < plan.at.count else { return }
        plan.at.remove(at: table.selectedRow)
        refresh()
    }

    @objc private func suggest() {
        pingSuggest(&plan)
        refresh()
    }

    func numberOfRows(in tableView: NSTableView) -> Int { plan.at.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let (w, opens) = pingWindows(plan, withPings: true)
        let detail: String
        if row < opens.count, opens[row] >= 0 {
            let win = w[opens[row]]
            detail = TR(.pingItem, hhmm(win.start % dayMinutes), hhmm(win.end % dayMinutes), duration(win.work))
        } else { detail = T(.pingIdle) }
        let v = NSStackView(views: [label(hhmm(plan.at[row])), label(detail, small: true)])
        v.orientation = .vertical
        v.alignment = .leading
        v.spacing = 1
        return v
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        if table.selectedRow >= 0 && table.selectedRow < plan.at.count { time.stringValue = hhmm(plan.at[table.selectedRow]) }
    }

    @objc private func accept() {
        changed()
        if plan.enabled && plan.days == 0 { showMessage(T(.pingNeedDay)); return }
        if plan.enabled && plan.at.isEmpty { showMessage(T(.pingNeedTime)); return }
        let before = App.shared.cfg.pings
        App.shared.cfg.pings = plan
        App.shared.save()
        let code = PingSchedule.apply(plan)
        if before != plan && !App.shared.demo { PingAgent.dropOnce() }   // it was worked out from the old plan
        if code == PingSchedule.translocated { showMessage(T(.pingMoveApp)); return }
        if code != 0 { showMessage(TR(.pingTaskFail, Int(code))) }
        App.shared.relayout()
        window.performClose(nil)
    }

    @objc private func cancel() { window.performClose(nil) }

    func windowWillClose(_ notification: Notification) {
        PingWindow.current = nil
        App.shared.windowClosed()
    }
}

/// The clock of the session pings.
final class ClockView: NSView {
    weak var owner: PingWindow?
    private enum Drag { case none, ping(Int), from, to }
    private var drag = Drag.none

    override var isFlipped: Bool { true }

    private var centre: CGPoint { CGPoint(x: bounds.midX, y: bounds.midY) }
    private var radius: CGFloat { min(bounds.width, bounds.height) / 2 - 18 }

    private func angle(_ minute: Int) -> CGFloat { -.pi / 2 + 2 * .pi * CGFloat(minute) / CGFloat(dayMinutes) }

    private func point(_ minute: Int, _ r: CGFloat) -> CGPoint {
        CGPoint(x: centre.x + r * cos(angle(minute)), y: centre.y + r * sin(angle(minute)))
    }

    private func minute(at p: CGPoint) -> Int {
        var a = atan2(p.y - centre.y, p.x - centre.x) + .pi / 2
        if a < 0 { a += 2 * .pi }
        return Int((a / (2 * .pi) * CGFloat(dayMinutes)).rounded()) % dayMinutes
    }

    private func arc(_ ctx: CGContext, _ a: Int, _ b: Int, _ r: CGFloat, _ w: CGFloat, _ c: CGColor) {
        ctx.setLineWidth(w)
        ctx.setStrokeColor(c)
        ctx.beginPath()
        ctx.addArc(center: centre, radius: r, startAngle: angle(a), endAngle: angle(b), clockwise: false)
        ctx.strokePath()
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext, let o = owner else { return }
        let p = o.plan, r = radius
        let colours: [NSColor] = [.systemBlue, .systemOrange, .systemPurple, .systemTeal, .systemPink, .systemYellow]
        // the face and the hours
        arc(ctx, 0, dayMinutes, r, 2, NSColor.separatorColor.cgColor)
        for h in 0..<24 {
            let a = point(h * 60, r - 8), b = point(h * 60, r - (h % 6 == 0 ? 18 : 12))
            ctx.setStrokeColor(NSColor.tertiaryLabelColor.cgColor)
            ctx.setLineWidth(h % 6 == 0 ? 2 : 1)
            ctx.strokeLineSegments(between: [a, b])
        }
        for h in [0, 6, 12, 18] {
            let pt = point(h * 60, r - 30)
            let s = NSAttributedString(string: String(h), attributes: [.font: NSFont.systemFont(ofSize: 10),
                                                                        .foregroundColor: NSColor.secondaryLabelColor])
            s.draw(at: CGPoint(x: pt.x - s.size().width / 2, y: pt.y - s.size().height / 2))
        }
        // the working hours, and the windows inside them
        arc(ctx, p.workFrom, p.workTo, r + 8, 6, NSColor.systemGreen.cgColor)
        for w in pingWindows(p, withPings: true).windows {
            let c = w.ping >= 0 ? colours[w.ping % colours.count] : NSColor.systemGray
            arc(ctx, w.start, w.end, r - 44, 10, c.withAlphaComponent(0.35).cgColor)
            let lo = max(w.start, p.workFrom), hi = min(w.end, p.workTo)
            if hi > lo { arc(ctx, lo, hi, r - 44, 10, c.cgColor) }
        }
        // the pings
        for (k, t) in p.at.enumerated() {
            let pt = point(t, r)
            ctx.setFillColor(colours[k % colours.count].cgColor)
            ctx.fillEllipse(in: CGRect(x: pt.x - 7, y: pt.y - 7, width: 14, height: 14))
        }
        // now, on this computer's clock
        let now = weekdayMinute(Date()).minute
        ctx.setStrokeColor(NSColor.systemRed.cgColor)
        ctx.setLineWidth(2)
        ctx.strokeLineSegments(between: [centre, point(now, r - 54)])
        // the counts in the middle
        let fresh = NSAttributedString(string: String(pingFreshLimits(p, withPings: true)),
                                       attributes: [.font: NSFont.systemFont(ofSize: 30, weight: .semibold),
                                                    .foregroundColor: NSColor.labelColor])
        fresh.draw(at: CGPoint(x: centre.x - fresh.size().width / 2, y: centre.y - 46))
        let small: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 10), .foregroundColor: NSColor.secondaryLabelColor]
        let lines = T(.pingFresh) + "\n" + TR(.pingWithout, pingFreshLimits(p, withPings: false))
        let s = NSAttributedString(string: lines, attributes: small)
        s.draw(in: CGRect(x: centre.x - 60, y: centre.y - 8, width: 120, height: 48))
        let n = NSAttributedString(string: TR(.pingNow, hhmm(now)), attributes: [.font: NSFont.systemFont(ofSize: 10),
                                                                                .foregroundColor: NSColor.systemRed])
        n.draw(at: CGPoint(x: centre.x - n.size().width / 2, y: centre.y + 36))
    }

    override func mouseDown(with e: NSEvent) {
        guard let o = owner else { return }
        let pt = convert(e.locationInWindow, from: nil)
        if e.clickCount == 2 {
            var p = o.plan
            if p.at.count < maxPings { p.at.append(minute(at: pt) / 5 * 5); o.setPlan(p) }
            return
        }
        let near: (Int) -> Bool = { m in hypot(self.point(m, self.radius).x - pt.x, self.point(m, self.radius).y - pt.y) < 12 }
        let nearBand: (Int) -> Bool = { m in hypot(self.point(m, self.radius + 8).x - pt.x, self.point(m, self.radius + 8).y - pt.y) < 12 }
        if let k = o.plan.at.firstIndex(where: near) { drag = .ping(k) }
        else if nearBand(o.plan.workFrom) { drag = .from }
        else if nearBand(o.plan.workTo) { drag = .to }
        else { drag = .none }
    }

    override func mouseDragged(with e: NSEvent) {
        guard let o = owner else { return }
        let m = minute(at: convert(e.locationInWindow, from: nil)) / 5 * 5
        var p = o.plan
        switch drag {
        case .ping(let k) where k < p.at.count: p.at[k] = m
        case .from: p.workFrom = m
        case .to: p.workTo = m == 0 ? dayMinutes : m
        default: return
        }
        o.plan = p
        needsDisplay = true
    }

    override func mouseUp(with e: NSEvent) {
        if case .none = drag { return }
        drag = .none
        owner?.setPlan(owner?.plan ?? PingPlan())
    }
}
