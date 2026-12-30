#!/usr/bin/env python3
# embed_probes.py
# Faro for macOS: how much of your Claude plan is left, on every computer you use.
#
# Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
# Date: December 14, 2026
# SPDX-License-Identifier: GPL-2.0-only
#
# Writes Sources/FaroCore/Probes.swift from probes/probe_posix.py and probes/probe_windows.ps1:
# the two scripts as Swift raw strings, which Faro feeds to python3 or PowerShell over ssh.
# "--check" only says whether Probes.swift is up to date (tools/audit_sources.py runs it).
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Sources", "FaroCore", "Probes.swift")

HEAD = """//
// Probes.swift
// Faro for macOS: how much of your Claude plan is left, on every computer you use.
//
// Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
// Date: December 14, 2026
// SPDX-License-Identifier: GPL-2.0-only
//
// Written by tools/embed_probes.py from probes/: do not change it by hand.
//

enum Probes {
"""


def raw(name, path):
    with open(path, encoding="utf-8") as f:
        body = f.read().replace("\r\n", "\n")
    if '"""#' in body:
        sys.exit("%s holds the end of a Swift raw string" % path)
    return '    static let %s = #"""\n%s"""#\n' % (name, body)


def build():
    return (HEAD + raw("posix", os.path.join(ROOT, "probes", "probe_posix.py")) + "\n"
            + raw("windows", os.path.join(ROOT, "probes", "probe_windows.ps1")) + "}\n")


def main():
    text = build()
    if "--check" in sys.argv:
        with open(OUT, encoding="utf-8") as f:
            same = f.read() == text
        print("Probes.swift is up to date" if same else "Probes.swift is out of date: run tools/embed_probes.py")
        sys.exit(0 if same else 1)
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print("wrote", os.path.relpath(OUT, ROOT))


main()
