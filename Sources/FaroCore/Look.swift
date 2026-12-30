//
// Look.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// The colours of each theme and colour set, the same as the Windows and Linux versions, and
// how large a resizable window may grow.
//

/// The colours of a theme as 0xAARRGGBB. pixel: drawn like an old handheld's screen (the two
/// Retro themes).
public struct Palette {
    public var back, text, dim, track, green, amber, red, hover: UInt32
    public var pixel: Bool
}

/// Dark (Night, Ocean, Retro dark, High contrast black) and light (Paper, Sand, Retro light,
/// High contrast white). The green, amber and red of the light ones are darker, so they read on
/// a light background. The two High contrast themes are solid black or white, with every text
/// at full strength and colours bright enough to stand out on them.
let themes: [Palette] = [
    Palette(back: 0xDE18_1A20, text: 0xFFE8_EAED, dim: 0xFFAE_B4BF, track: 0xFF3A_3F4A, green: 0xFF5C_C98A, amber: 0xFFF2_B84B, red: 0xFFFF_6B6B, hover: 0x30FF_FFFF, pixel: false),
    Palette(back: 0xE60F_1E2E, text: 0xFFE6_F0FA, dim: 0xFF9F_B3C8, track: 0xFF2A_3F55, green: 0xFF4F_D1A5, amber: 0xFFF5_C04A, red: 0xFFFF_7A7A, hover: 0x30FF_FFFF, pixel: false),
    Palette(back: 0xF2FA_FAF7, text: 0xFF1F_2328, dim: 0xFF5F_6670, track: 0xFFDA_DDE2, green: 0xFF2E_9E62, amber: 0xFFB5_7B06, red: 0xFFD6_4545, hover: 0x1800_0000, pixel: false),
    Palette(back: 0xF2F4_EBDD, text: 0xFF3A_2E22, dim: 0xFF7A_6A58, track: 0xFFE0_D3BF, green: 0xFF3C_8F5A, amber: 0xFFAD_6F0C, red: 0xFFC4_4536, hover: 0x1800_0000, pixel: false),
    Palette(back: 0xFF0E_1A12, text: 0xFFB8_F0A0, dim: 0xFF6E_9E62, track: 0xFF24_402A, green: 0xFF7E_E070, amber: 0xFFF0_C850, red: 0xFFF0_6048, hover: 0x3058_F070, pixel: true),
    Palette(back: 0xFFF8_F8F0, text: 0xFF28_2830, dim: 0xFF68_6878, track: 0xFFD8_D8D0, green: 0xFF30_A048, amber: 0xFFD0_8818, red: 0xFFD8_3830, hover: 0x2028_2830, pixel: true),
    Palette(back: 0xFF00_0000, text: 0xFFFF_FFFF, dim: 0xFFE0_E0E0, track: 0xFF5C_5C5C, green: 0xFF3C_FF78, amber: 0xFFFF_D600, red: 0xFFFF_5A5A, hover: 0x50FF_FFFF, pixel: false),
    Palette(back: 0xFFFF_FFFF, text: 0xFF00_0000, dim: 0xFF24_2424, track: 0xFFA8_A8A8, green: 0xFF00_6B2C, amber: 0xFF8A_5800, red: 0xFFB0_001E, hover: 0x3000_0000, pixel: false),
]

/// The colour sets of Settings: low, middle and high use, each for a dark and a light
/// background, and the tint Retro dark takes from them.
struct ColourSet { var low, mid, high: (UInt32, UInt32); var tint: Int }

let colourSets: [ColourSet] = [
    ColourSet(low: (0, 0), mid: (0, 0), high: (0, 0), tint: 1),                                                        // the theme's
    ColourSet(low: (0xFF5C_C98A, 0xFF2E_9E62), mid: (0xFFF2_B84B, 0xFFB5_7B06), high: (0xFFFF_6B6B, 0xFFD6_4545), tint: 0), // green, yellow, red
    ColourSet(low: (0xFF5A_A8FF, 0xFF2F_6FD0), mid: (0xFFF2_B84B, 0xFFB5_7B06), high: (0xFFFF_6B6B, 0xFFD6_4545), tint: 1), // blue, yellow, red
    ColourSet(low: (0xFF5A_A8FF, 0xFF2F_6FD0), mid: (0xFFFF_9040, 0xFFD0_6010), high: (0xFFFF_6B6B, 0xFFD6_4545), tint: 1), // blue, orange, red
    ColourSet(low: (0xFF5A_D8F0, 0xFF1A_8CAA), mid: (0xFFF2_D04B, 0xFFA8_8A06), high: (0xFFF0_70D0, 0xFFB0_3090), tint: 2), // cyan, yellow, magenta
    ColourSet(low: (0xFF3C_C8B0, 0xFF16_907E), mid: (0xFFFF_9040, 0xFFD0_6010), high: (0xFFFF_7EB6, 0xFFC8_407E), tint: 3), // teal, orange, pink
    ColourSet(low: (0xFFB4_8CFF, 0xFF7A_4CC8), mid: (0xFFFF_9040, 0xFFD0_6010), high: (0xFFFF_6B6B, 0xFFD6_4545), tint: 4), // purple, orange, red
]

/// Retro dark in each tint (green, blue, cyan, teal, purple): back, text, dim, track.
let tints: [[UInt32]] = [
    [0xFF0E_1A12, 0xFFB8_F0A0, 0xFF6E_9E62, 0xFF24_402A],
    [0xFF0C_1428, 0xFFB0_D4FF, 0xFF6C_8CC0, 0xFF1E_2E50],
    [0xFF0A_1A20, 0xFFA8_ECF8, 0xFF5E_9EAE, 0xFF1A_3A44],
    [0xFF0A_1A18, 0xFFA0_F0E0, 0xFF5E_A096, 0xFF1A_3C38],
    [0xFF16_0E24, 0xFFD8_C4FF, 0xFF8C_78B8, 0xFF30_244A],
]

/// The theme as drawn now: its own colours, with the colour set, the tint and the opacity
/// chosen in Settings.
public func palette(theme: Theme, colours: Int, opacity: Int) -> Palette {
    var now = themes[theme.rawValue]
    let b = now.back
    let light = Int((b >> 16) & 255) + Int((b >> 8) & 255) + Int(b & 255) > 384
    var set = colours > 0 && colours < paletteCount ? colours : 0
    if set == 0 && theme == .retroDark { set = 2 }
    if set > 0 {
        let c = colourSets[set]
        now.green = light ? c.low.1 : c.low.0
        now.amber = light ? c.mid.1 : c.mid.0
        now.red = light ? c.high.1 : c.high.0
        now.hover = (now.green & 0x00FF_FFFF) | (light ? 0x2800_0000 : 0x3000_0000)
    }
    if theme == .retroDark {
        let t = tints[colourSets[set].tint]
        now.back = t[0]; now.text = t[1]; now.dim = t[2]; now.track = t[3]
    }
    if opacity > 0 { now.back = (now.back & 0x00FF_FFFF) | (UInt32(opacity * 255 / 100) << 24) }
    return now
}

/// The colour of a percentage: green below 50, amber from 50, red from 80.
/// The palette of a computer that is switched off: every colour is the theme's grey, at part of
/// its strength.
public func faded(_ p: Palette) -> Palette {
    var f = p
    let grey = (p.dim & 0x00FF_FFFF) | 0x9000_0000
    f.text = grey; f.dim = grey; f.green = grey; f.amber = grey; f.red = grey
    return f
}

public func level(_ p: Palette, _ pct: Double) -> UInt32 { pct >= 80 ? p.red : pct >= 50 ? p.amber : p.green }

let growMax = 135                       // the largest size, in percent of the designed one

/// The largest size of a window designed at w x h on a screen of sw x sh: a third larger at
/// most, never past the screen, and all the screen has when it is smaller than the window.
public func layoutLargest(_ w: Int, _ h: Int, _ sw: Int, _ sh: Int) -> (Int, Int) {
    (max(min(w * growMax / 100, sw), min(w, sw)), max(min(h * growMax / 100, sh), min(h, sh)))
}
