//
// main.swift (faro-selftest)
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// The self-test of FaroCore without the app, so that it also runs where AppKit does not (the
// author checks it on Linux before a Mac is at hand). Exit code = failures.
//

import FaroCore

#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

exit(SelfTest.run())
