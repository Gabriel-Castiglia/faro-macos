//
// Version.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// The version, its date and the project page, written here only. tools/make_app.sh reads them
// from this file for Info.plist, and tools/audit_sources.py checks that nothing else writes them.
//

public enum FaroVersion {
    public static let string = "1.2.7"
    public static let date = "2026-12-23"
    public static let repoPage = "github.com/Gabriel-Castiglia/faro-macos"
    public static let repo = "Gabriel-Castiglia/faro-macos"
}
