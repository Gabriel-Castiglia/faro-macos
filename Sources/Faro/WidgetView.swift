//
// WidgetView.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// Painting the widget, the same face as the Windows and Linux versions: one block per computer
// with the name and the plan, a bar for the 5-hour session, one for the week and one for each
// model with a weekly limit of its own, a line saying how fresh the numbers are, and a two-ring
// gauge (the week outside, the session inside). The window is transparent, so the rounded
// panel blends with whatever is behind it. The view draws at its design size times the size
// chosen for its screen.
//

import AppKit
import FaroCore

/// The header buttons, then the session pings' badge.
enum Hit: Int { case none = 0, refresh, settings, hide, close, pings }

enum Metrics {
    static let width: CGFloat = 460
    static let padX: CGFloat = 14
    static let headH: CGFloat = 30
    static let blockH: CGFloat = 78
    static let rowH: CGFloat = 19
    static let blockGap: CGFloat = 10
    static let barW: CGFloat = 110
    static let ring: CGFloat = 76
    static let button: CGFloat = 24

    static func blockHeight(_ u: Usage) -> CGFloat { blockH + rowH * CGFloat(u.last.models.count) }

    /// The height of the widget at scale 1.
    static func height(_ usage: [Usage], status: String) -> CGFloat {
        var h = headH + 6 + (status.isEmpty ? 0 : 20)
        if usage.isEmpty { return h + 30 }
        for u in usage { h += blockHeight(u) + blockGap }
        return h - blockGap + 12
    }
}

final class WidgetView: NSView {
    var zoom: CGFloat = 1
    var hover: Hit = .none
    private var pressed: Hit = .none
    private var buttonX = [CGFloat](repeating: 0, count: 6)
    private var badgeW: CGFloat = 0

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // ------------------------------------------------------------------ painting

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(bounds)
        ctx.saveGState()
        ctx.scaleBy(x: zoom, y: zoom)
        paint(ctx, hover: hover)
        ctx.restoreGState()
    }

    /// The whole widget at scale 1 (the caller scales the context).
    func paint(_ ctx: CGContext, hover: Hit) {
        let a = App.shared
        let p = Painter(ctx: ctx, look: a.look, lang: a.cfg.lang)
        let height = Metrics.height(a.usage, status: a.statusText)
        ctx.setShouldAntialias(!p.pixel)
        p.roundRect(CGRect(x: 0, y: 0, width: Metrics.width, height: height), 12, p.look.back)
        if p.pixel {
            // the frame of an old dialog box: a thick line, and a thin one inside it
            let w = Metrics.width
            var c = (p.look.back & 0xFF00_0000) | (p.look.text & 0x00FF_FFFF)
            p.fillRect(CGRect(x: 2, y: 2, width: w - 4, height: 3), c)
            p.fillRect(CGRect(x: 2, y: height - 5, width: w - 4, height: 3), c)
            p.fillRect(CGRect(x: 2, y: 2, width: 3, height: height - 4), c)
            p.fillRect(CGRect(x: w - 5, y: 2, width: 3, height: height - 4), c)
            c = (p.look.back & 0xFF00_0000) | (p.look.dim & 0x00FF_FFFF)
            p.fillRect(CGRect(x: 7, y: 7, width: w - 14, height: 1), c)
            p.fillRect(CGRect(x: 7, y: height - 8, width: w - 14, height: 1), c)
            p.fillRect(CGRect(x: 7, y: 7, width: 1, height: height - 14), c)
            p.fillRect(CGRect(x: w - 8, y: 7, width: 1, height: height - 14), c)
        }
        header(p, hover: hover)
        var y = Metrics.headH + 6
        if !a.statusText.isEmpty {
            p.text(a.statusText, Metrics.padX, y - 4, Metrics.width - 2 * Metrics.padX, 18, size: 10, p.look.amber)
            y += 20
        }
        if a.sources.isEmpty {
            p.text(T(.empty), Metrics.padX, y, Metrics.width - 2 * Metrics.padX, 22, size: 11, p.look.dim)
        }
        for i in a.sources.indices {
            block(p, a.sources[i], a.usage[i], y)
            y += Metrics.blockHeight(a.usage[i]) + Metrics.blockGap
        }
    }

    /// The header buttons are drawn as lines, so they look the same everywhere.
    private func glyph(_ p: Painter, _ which: Hit, _ x: CGFloat, _ y: CGFloat, _ c: UInt32) {
        let ctx = p.ctx, cx = x + Metrics.button / 2, cy = y + Metrics.button / 2
        ctx.setStrokeColor(cg(c))
        ctx.setLineWidth(1.6)
        ctx.setLineCap(.round)
        ctx.beginPath()
        switch which {
        case .refresh:
            // a circle turning clockwise, open at the top right, and a solid head along the
            // circle where it ends (y grows downwards: a growing angle turns clockwise)
            let r: CGFloat = 5.8, a0: CGFloat = 20 * .pi / 180, a1: CGFloat = 290 * .pi / 180
            ctx.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: a0, endAngle: a1, clockwise: false)
            ctx.strokePath()
            let end = CGPoint(x: cx + r * cos(a1), y: cy + r * sin(a1))
            let d = CGPoint(x: -sin(a1), y: cos(a1)), n = CGPoint(x: cos(a1), y: sin(a1))
            ctx.setFillColor(cg(c))
            ctx.move(to: CGPoint(x: end.x + d.x * 3.6, y: end.y + d.y * 3.6))
            ctx.addLine(to: CGPoint(x: end.x - d.x * 1.2 + n.x * 3.4, y: end.y - d.y * 1.2 + n.y * 3.4))
            ctx.addLine(to: CGPoint(x: end.x - d.x * 1.2 - n.x * 3.4, y: end.y - d.y * 1.2 - n.y * 3.4))
            ctx.closePath()
            ctx.fillPath()
        case .settings:
            for k in 0..<8 {
                let a = CGFloat(k) * .pi / 4
                ctx.move(to: CGPoint(x: cx + 5 * cos(a), y: cy + 5 * sin(a)))
                ctx.addLine(to: CGPoint(x: cx + 7.5 * cos(a), y: cy + 7.5 * sin(a)))
            }
            ctx.strokePath()
            ctx.addEllipse(in: CGRect(x: cx - 4.5, y: cy - 4.5, width: 9, height: 9))
        case .hide:
            ctx.move(to: CGPoint(x: cx - 6, y: cy))
            ctx.addLine(to: CGPoint(x: cx + 6, y: cy))
        case .close:
            ctx.move(to: CGPoint(x: cx - 5.5, y: cy - 5.5))
            ctx.addLine(to: CGPoint(x: cx + 5.5, y: cy + 5.5))
            ctx.move(to: CGPoint(x: cx + 5.5, y: cy - 5.5))
            ctx.addLine(to: CGPoint(x: cx - 5.5, y: cy + 5.5))
        default: break
        }
        ctx.strokePath()
        ctx.setLineCap(.butt)
    }

    private func header(_ p: Painter, hover: Hit) {
        let a = App.shared
        var x = Metrics.width - Metrics.padX - 4 * Metrics.button
        let badge = pingBadge(a.cfg.pings)
        let on = a.cfg.pings.active

        // the session pings' badge, just before the buttons: a dot (lit when they are on) and
        // the time of the next one
        badgeW = p.textWidth(badge, size: 10) + 22
        let bx = x - badgeW - 6
        buttonX[Hit.pings.rawValue] = bx
        if hover == .pings { p.roundRect(CGRect(x: bx, y: 6, width: badgeW, height: Metrics.button), 5, p.look.hover) }
        p.roundRect(CGRect(x: bx + 6, y: 14, width: 8, height: 8), 4, on ? p.look.green : p.look.track)
        p.text(badge, bx + 18, 8, badgeW - 18, 20, size: 10, on ? p.look.text : p.look.dim)

        let titleW = p.text(T(.windowTitle), Metrics.padX, 8, 120, 20, size: 14, bold: true, p.look.text)
        p.text(T(.ringLegend), Metrics.padX + titleW + 10, 8, bx - Metrics.padX - titleW - 14, 20, size: 10, p.look.dim)
        for h in [Hit.refresh, .settings, .hide, .close] {
            buttonX[h.rawValue] = x
            if hover == h { p.roundRect(CGRect(x: x, y: 6, width: Metrics.button, height: Metrics.button), 5, p.look.hover) }
            glyph(p, h, x, 6, h == .close && hover == h ? p.look.red : p.look.dim)
            x += Metrics.button
        }
    }

    /// One bar row: a label, the bar, and "NN %   resets ...".
    private func barRow(_ p: Painter, _ y: CGFloat, _ labelW: CGFloat, _ label: String, _ pct: Double?, _ reset: Int64,
                        weekly: Bool) {
        let bx = Metrics.padX + labelW + 8, v = min(max(pct ?? 0, 0), 100)
        p.text(label, Metrics.padX, y, labelW, 18, size: 11, p.look.dim)
        if p.pixel {
            // 11 blocks of 10 px, as many lit as the percentage reaches
            let lit = v > 0 ? Int((v * 11 / 100).rounded(.up)) : 0
            for k in 0..<11 {
                p.fillRect(CGRect(x: bx + CGFloat(k) * 10, y: y + 4, width: 8, height: 10), k < lit ? level(p.look, v) : p.look.track)
            }
        } else {
            p.roundRect(CGRect(x: bx, y: y + 5.5, width: Metrics.barW, height: 7), 3.5, p.look.track)
            if v > 0 { p.roundRect(CGRect(x: bx, y: y + 5.5, width: Metrics.barW * CGFloat(v) / 100, height: 7), 3.5, level(p.look, v)) }
        }
        let right: String
        if let pct = pct { right = String(format: "%.0f %%   ", pct) + formatReset(reset, weekly: weekly) }
        else { right = T(weekly ? .noData : .noSession) }
        let rx = bx + Metrics.barW + 8
        p.text(right, rx, y, Metrics.width - Metrics.padX - Metrics.ring - 12 - rx, 18, size: 11, p.look.text)
    }

    private func block(_ painter: Painter, _ s: Source, _ u: Usage, _ y: CGFloat) {
        let p = u.off ? Painter(ctx: painter.ctx, look: faded(painter.look), lang: painter.lang) : painter
        let r = u.last, h = Metrics.blockHeight(u)
        let cx = Metrics.width - Metrics.padX - Metrics.ring / 2, cy = y + h / 2
        let nameW = min(p.textWidth(s.name, size: 12, bold: true), 220)
        p.text(s.name, Metrics.padX, y, nameW + 2, 20, size: 12, bold: true, p.look.text)
        if !r.plan.isEmpty { p.text(r.plan, Metrics.padX + nameW + 8, y, 160, 20, size: 11, p.look.dim) }

        // the labels share one width: the widest of them
        var labelW = max(p.textWidth(T(.rowSession), size: 11), p.textWidth(T(.rowWeek), size: 11))
        for m in r.models { labelW = max(labelW, p.textWidth(m.name, size: 11)) }
        labelW = labelW < 64 ? 64 : labelW > 110 ? 110 : labelW + 2
        barRow(p, y + 21, labelW, T(.rowSession), r.s5h, r.s5hReset, weekly: false)
        barRow(p, y + 21 + Metrics.rowH, labelW, T(.rowWeek), r.week, r.weekReset, weekly: true)
        var rowY = y + 21 + 2 * Metrics.rowH
        for m in r.models {
            barRow(p, rowY, labelW, m.name, m.pct, m.reset, weekly: true)
            rowY += Metrics.rowH
        }
        let st = sourceStatus(u)
        p.text(st.text, Metrics.padX, rowY + 1, Metrics.width - 2 * Metrics.padX - Metrics.ring - 8, 16, size: 10,
               st.severity == .error ? p.look.red : st.severity == .warning ? p.look.amber : p.look.dim)

        p.ring(cx, cy, radius: Metrics.ring / 2 - 1, width: 9, pct: r.week)
        p.ring(cx, cy, radius: Metrics.ring / 2 - 13, width: 8, pct: r.s5h)
        let mid = r.s5h.map { String(format: "%.0f%%", $0) } ?? "—"
        p.text(mid, cx - 25, cy - 9, 50, 18, size: 10, bold: true, p.look.text, align: .center)
    }

    // ------------------------------------------------------------------ the mouse

    func button(at pt: NSPoint) -> Hit {
        let x = pt.x / zoom, y = pt.y / zoom
        guard y >= 6 && y <= 6 + Metrics.button else { return .none }
        for h in [Hit.refresh, .settings, .hide, .close] where buttonX[h.rawValue] > 0 {
            if x >= buttonX[h.rawValue] && x < buttonX[h.rawValue] + Metrics.button { return h }
        }
        if buttonX[Hit.pings.rawValue] > 0 && x >= buttonX[Hit.pings.rawValue] && x < buttonX[Hit.pings.rawValue] + badgeW {
            return .pings
        }
        return .none
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self))
    }

    override func mouseMoved(with e: NSEvent) {
        let h = button(at: convert(e.locationInWindow, from: nil))
        guard h != hover else { return }
        hover = h
        let tips: [Hit: S] = [.refresh: .tipRefresh, .settings: .tipSettings, .hide: .tipHide, .close: .tipClose,
                              .pings: .pingTitle]
        toolTip = tips[h].map(T)
        needsDisplay = true
    }

    override func mouseExited(with e: NSEvent) {
        hover = .none
        needsDisplay = true
    }

    override func mouseDown(with e: NSEvent) {
        pressed = button(at: convert(e.locationInWindow, from: nil))
        if pressed != .none { return }
        // anywhere but a button moves the widget
        window?.performDrag(with: e)
        if let w = window as? WidgetPanel { App.shared.widgetMoved(w) }
    }

    override func mouseUp(with e: NSEvent) {
        let h = button(at: convert(e.locationInWindow, from: nil))
        defer { pressed = .none }
        guard h != .none && h == pressed else { return }
        App.shared.button(h)
    }

    override func menu(for event: NSEvent) -> NSMenu? { App.shared.buildMenu(withShow: false) }
}

/// The widget's window: no frame, no shadow of its own, on every desktop Space (never over an app
/// in full screen), out of the Dock and the window cycling.
final class WidgetPanel: NSPanel {
    let view = WidgetView()
    var screenKeyText = ""          // the screen this copy belongs to

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: Metrics.width, height: 200),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovableByWindowBackground = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        contentView = view
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
