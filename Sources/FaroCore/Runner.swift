//
// Runner.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// Running a program with something on its standard input, reading what it prints, and
// stopping it when it runs out of time (macOS has no timeout command).
//

import Foundation

/// A value filled in by another thread and read once that thread has signalled it is done.
final class Box<T>: @unchecked Sendable {
    var value: T
    init(_ v: T) { value = v }
}

public struct RunResult {
    public var status: Int32        // the exit status; -1: it could not start; 124: out of time
    public var out: String
    public var err: String
}

/// Text from bytes: anything that is not UTF-8 becomes U+FFFD (a Windows console may answer in
/// its own code page; the probe's answer itself is plain ASCII).
func text(_ d: Data) -> String { String(decoding: d, as: UTF8.self) }

/// Runs `exe` with `args`, `input` on its standard input, for at most `seconds`. Blocks the
/// calling thread: call it off the main thread.
public func runProgram(_ exe: String, _ args: [String], input: String? = nil, seconds: Double,
                       environment: [String: String]? = nil, directory: String? = nil) -> RunResult {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: exe)
    p.arguments = args
    if let e = environment { p.environment = e }
    if let d = directory { p.currentDirectoryURL = URL(fileURLWithPath: d) }
    let inPipe = Pipe(), outPipe = Pipe(), errPipe = Pipe()
    p.standardInput = inPipe
    p.standardOutput = outPipe
    p.standardError = errPipe
    do { try p.run() } catch { return RunResult(status: -1, out: "", err: error.localizedDescription) }

    // both outputs are read while the program runs, so that neither pipe fills up and blocks it
    let outData = Box(Data()), errData = Box(Data())
    let group = DispatchGroup()
    group.enter()
    DispatchQueue.global().async { outData.value = outPipe.fileHandleForReading.readDataToEndOfFile(); group.leave() }
    group.enter()
    DispatchQueue.global().async { errData.value = errPipe.fileHandleForReading.readDataToEndOfFile(); group.leave() }

    if let input = input, let d = input.data(using: .utf8) {
        DispatchQueue.global().async {
            // a program that quit without reading it (ssh that could not connect) is no error;
            // write(_:) would raise an exception that Swift cannot catch
            try? inPipe.fileHandleForWriting.write(contentsOf: d)
            try? inPipe.fileHandleForWriting.close()
        }
    } else {
        try? inPipe.fileHandleForWriting.close()
    }

    var timedOut = false
    let done = DispatchSemaphore(value: 0)
    DispatchQueue.global().async { p.waitUntilExit(); done.signal() }
    if done.wait(timeout: .now() + seconds) == .timedOut {
        timedOut = true
        p.terminate()
        if done.wait(timeout: .now() + 5) == .timedOut { kill(p.processIdentifier, SIGKILL); done.wait() }
        // a child it left behind (claude starts others) may still hold its outputs open: they
        // are not waited for, or the measurement of this computer would never end
        if group.wait(timeout: .now() + 5) == .timedOut { return RunResult(status: 124, out: "", err: "") }
    }
    group.wait()
    return RunResult(status: timedOut ? 124 : p.terminationStatus, out: text(outData.value), err: text(errData.value))
}

/// The first of `places` that is an executable file.
public func firstExecutable(_ places: [String]) -> String? {
    places.first { FileManager.default.isExecutableFile(atPath: $0) }
}

/// Claude Code of this user: the native install first, then the usual places of npm and
/// Homebrew (an app started by the system has a short PATH, so they are looked at by name).
public func findClaude() -> String? {
    let home = FileManager.default.homeDirectoryForCurrentUser.path
    var places = [home + "/.local/bin/claude", home + "/.claude/local/claude",
                  "/opt/homebrew/bin/claude", "/usr/local/bin/claude"]
    for dir in (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":") {
        places.append(String(dir) + "/claude")
    }
    return firstExecutable(places)
}
