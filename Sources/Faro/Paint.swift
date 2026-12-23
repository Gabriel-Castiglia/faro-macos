//
// Paint.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// The small drawing tools the widget and the clock share: colours from 0xAARRGGBB, rectangles
// (round, or on whole pixels for the Retro themes), one line of text cut with an ellipsis, and
// rings. Every view that uses them is flipped, so y grows downwards as in the other versions.
//

import AppKit
import FaroCore

func cg(_ argb: UInt32) -> CGColor {
    CGColor(srgbRed: CGFloat((argb >> 16) & 255) / 255, green: CGFloat((argb >> 8) & 255) / 255,
            blue: CGFloat(argb & 255) / 255, alpha: CGFloat(argb >> 24) / 255)
}

func ns(_ argb: UInt32) -> NSColor { NSColor(cgColor: cg(argb)) ?? .white }

struct Painter {
    let ctx: CGContext
    let look: Palette
    let lang: Lang

    static let monoShrink: CGFloat = 0.86   // the monospaced font is wider: a little smaller, so the lines fit

    var pixel: Bool { look.pixel }

    /// A filled rectangle on whole device pixels.
    func fillRect(_ r: CGRect, _ c: UInt32) {
        let d = ctx.convertToDeviceSpace(r).integral
        ctx.setFillColor(cg(c))
        ctx.fill(ctx.convertToUserSpace(d))
    }

    /// A filled rectangle with round corners of radius `radius` (square in the Retro themes).
    func roundRect(_ r: CGRect, _ radius: CGFloat, _ c: UInt32) {
        if pixel { fillRect(r, c); return }
        let rr = min(radius, r.height / 2, r.width / 2)
        ctx.setFillColor(cg(c))
        ctx.addPath(CGPath(roundedRect: r, cornerWidth: rr, cornerHeight: rr, transform: nil))
        ctx.fillPath()
    }

    func font(_ size: CGFloat, bold: Bool) -> NSFont {
        if pixel { return NSFont.monospacedSystemFont(ofSize: size * Painter.monoShrink, weight: bold ? .bold : .regular) }
        return NSFont.systemFont(ofSize: size, weight: bold ? .semibold : .regular)
    }

    func attributes(_ size: CGFloat, bold: Bool, _ c: UInt32, align: NSTextAlignment) -> [NSAttributedString.Key: Any] {
        let p = NSMutableParagraphStyle()
        p.lineBreakMode = .byTruncatingTail
        p.alignment = align
        return [.font: font(size, bold: bold), .foregroundColor: ns(c), .paragraphStyle: p]
    }

    /// One line of text in a box, cut with an ellipsis, vertically centred. Returns its width.
    @discardableResult
    func text(_ t: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, size: CGFloat, bold: Bool = false,
              _ c: UInt32, align: NSTextAlignment = .left) -> CGFloat {
        if t.isEmpty { return 0 }
        let s = NSAttributedString(string: t, attributes: attributes(size, bold: bold, c, align: align))
        let natural = s.size()
        let width = w > 0 ? w : natural.width + 2
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
        ctx.setShouldAntialias(!pixel)
        ctx.setShouldSmoothFonts(!pixel)
        s.draw(with: CGRect(x: x, y: y + (h - natural.height) / 2, width: width, height: natural.height + 1),
               options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        NSGraphicsContext.restoreGraphicsState()
        return min(natural.width, width)
    }

    func textWidth(_ t: String, size: CGFloat, bold: Bool = false) -> CGFloat {
        NSAttributedString(string: t, attributes: [.font: font(size, bold: bold)]).size().width
    }

    /// A ring around (cx, cy): the track, and the arc of the percentage from the top, clockwise.
    func ring(_ cx: CGFloat, _ cy: CGFloat, radius: CGFloat, width: CGFloat, pct: Double?) {
        let r = radius - width / 2
        ctx.setLineWidth(width)
        // in a flipped view, an angle grows clockwise on screen
        let top = -CGFloat.pi / 2
        if pixel {
            // 24 blocks of 15 degrees, as many lit as the percentage reaches
            let lit = pct.map { $0 > 0 ? Int((min($0, 100) * 24 / 100).rounded(.up)) : 0 } ?? 0
            for k in 0..<24 {
                let a = top + (CGFloat(k) * 15 + 1.5) * .pi / 180
                ctx.beginPath()
                ctx.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: a, endAngle: a + 12 * .pi / 180, clockwise: false)
                ctx.setStrokeColor(cg(k < lit ? level(look, pct ?? 0) : look.track))
                ctx.strokePath()
            }
            return
        }
        ctx.beginPath()
        ctx.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: 0, endAngle: 2 * .pi, clockwise: false)
        ctx.setStrokeColor(cg(look.track))
        ctx.strokePath()
        guard let p = pct, p > 0 else { return }
        let v = min(p, 99.99)
        ctx.setLineCap(.round)
        ctx.beginPath()
        ctx.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: top, endAngle: top + 2 * .pi * CGFloat(v) / 100,
                   clockwise: false)
        ctx.setStrokeColor(cg(level(look, p)))
        ctx.strokePath()
        ctx.setLineCap(.butt)
    }
}
