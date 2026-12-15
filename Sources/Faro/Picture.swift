//
// Picture.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// Faro --picture=FILE: the widget with the invented computers of --demo, drawn off screen at
// twice its size into a PNG, for the README and the guides. With --window=settings, editor or
// pings, that window instead: built with the same invented computers, never put on screen, and
// drawn at the screen's scale.
//

import AppKit
import FaroCore

enum Picture {
    static func write(_ path: String, window: String? = nil) -> Bool {
        let a = App.shared
        let d = demoSources()
        a.sources = d.sources
        a.usage = d.usage
        a.cfg.pings.enabled = true
        a.cfg.pings.days = 0x1F
        pingSuggest(&a.cfg.pings)
        a.cfg.computers = d.sources
        if let name = window { return writeWindow(name, path) }
        let scale: CGFloat = 2
        let w = Int(Metrics.width * scale), h = Int((Metrics.height(a.usage, status: "") * scale).rounded(.up))
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
        // flipped, like the view: y grows downwards
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: scale, y: -scale)
        WidgetView().paint(ctx, hover: .none)
        guard let img = ctx.makeImage() else { return false }
        let rep = NSBitmapImageRep(cgImage: img)
        guard let png = rep.representation(using: .png, properties: [:]) else { return false }
        return (try? png.write(to: URL(fileURLWithPath: path))) != nil
    }

    /// One of the windows, drawn from its content view without ever being ordered in.
    private static func writeWindow(_ name: String, _ path: String) -> Bool {
        _ = NSApplication.shared
        NSApp.appearance = NSAppearance(named: .aqua)
        let w: NSWindow
        switch name {
        case "settings": w = SettingsWindow().window
        case "editor": w = EditorWindow.pictureWindow(source: App.shared.sources[1])
        case "pings": w = PingWindow(plan: App.shared.cfg.pings).window
        default: return false
        }
        guard let v = w.contentView else { return false }
        v.layoutSubtreeIfNeeded()
        v.displayIfNeeded()
        guard let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return false }
        v.cacheDisplay(in: v.bounds, to: rep)
        guard let png = rep.representation(using: .png, properties: [:]) else { return false }
        return (try? png.write(to: URL(fileURLWithPath: path))) != nil
    }
}
