// swift-tools-version:5.9
//
// Package.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// Three targets: FaroCore (Foundation only: what is measured, the session pings, the settings,
// the texts, versions and signatures), the app itself (AppKit) and faro-selftest, which runs the
// self-test of FaroCore without a window, also on Linux.

import PackageDescription

var products: [Product] = [.executable(name: "faro-selftest", targets: ["faro-selftest"])]
var targets: [Target] = [
    .target(name: "FaroCore", path: "Sources/FaroCore"),
    .executableTarget(name: "faro-selftest", dependencies: ["FaroCore"], path: "Sources/faro-selftest"),
]
#if os(macOS)
// the app needs AppKit: elsewhere only FaroCore and its self-test are built
products.append(.executable(name: "Faro", targets: ["Faro"]))
targets.append(.executableTarget(name: "Faro", dependencies: ["FaroCore"], path: "Sources/Faro"))
#endif

let package = Package(
    name: "Faro",
    platforms: [.macOS(.v13)],
    products: products,
    targets: targets
)
