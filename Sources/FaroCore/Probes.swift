//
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
    static let posix = #"""
# probe_posix.py
# Faro: how much of your Claude plan is left, on every computer you use.
#
# Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
# Date: December 14, 2026
# SPDX-License-Identifier: GPL-2.0-only
#
# Runs on the Linux or macOS computer whose Claude account is measured: Faro feeds it to
# "python3 -" through standard input, locally or over SSH. It reads the sign-in Claude Code
# keeps on that computer (a file on Linux, the login keychain on macOS), asks Anthropic for the
# usage of the plan and prints one line of JSON with percentages and reset times only. The
# token never leaves the computer and nothing is written to disk. Standard library only.
import json
import os
import shutil
import socket
import subprocess
import sys
import time
import urllib.request

USAGE_URL = "https://api.anthropic.com/api/oauth/usage"


def config_dir():
    return os.environ.get("CLAUDE_CONFIG_DIR") or os.path.join(os.path.expanduser("~"), ".claude")


def read_sign_in():
    """The claudeAiOauth block Claude Code keeps, or None when this user never signed in."""
    path = os.path.join(config_dir(), ".credentials.json")
    text = None
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            text = f.read()
    elif sys.platform == "darwin":
        r = subprocess.run(["security", "find-generic-password", "-s", "Claude Code-credentials", "-w"],
                           capture_output=True, text=True, timeout=20)
        text = r.stdout if r.returncode == 0 else None
    if not text:
        return None
    return json.loads(text).get("claudeAiOauth")


def renew():
    """Asks Claude Code to renew its access token (print mode, no settings, no session kept).
    A local command: no model turn, nothing spent from the plan."""
    home = os.path.expanduser("~")
    claude = None
    for c in (os.path.join(home, ".local", "bin", "claude"), os.path.join(home, ".claude", "local", "claude"),
              shutil.which("claude")):
        if c and os.access(c, os.X_OK):
            claude = c
            break
    if not claude:
        raise RuntimeError("NOCLAUDE")
    subprocess.run([claude, "-p", "/usage", "--setting-sources=", "--no-session-persistence"], cwd=home,
                   stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=90)


def ipv4_only():
    """A network with a broken IPv6 route made requests wait for their whole timeout."""
    real = socket.getaddrinfo

    def v4(host, *args, **kwargs):
        found = [a for a in real(host, *args, **kwargs) if a[0] == socket.AF_INET]
        return found or real(host, *args, **kwargs)
    socket.getaddrinfo = v4


def main():
    out = {"ok": False, "host": socket.gethostname()}
    try:
        c = read_sign_in()
        if not c or not c.get("accessToken"):
            raise RuntimeError("NOLOGIN")
        now = int(time.time())
        if int(c.get("expiresAt", 0)) // 1000 < now + 120:
            renew()
            c = read_sign_in() or {}
            if int(c.get("expiresAt", 0)) // 1000 < now:
                raise RuntimeError("EXPIRED")
        out["plan"] = c.get("subscriptionType")
        out["tier"] = c.get("rateLimitTier")
        if c.get("refreshTokenExpiresAt"):
            out["login_ends"] = int(c["refreshTokenExpiresAt"]) // 1000
        ipv4_only()
        rq = urllib.request.Request(USAGE_URL, headers={
            "Authorization": "Bearer " + c["accessToken"],
            "anthropic-beta": "oauth-2025-04-20",
            "User-Agent": "claude-code/2.1"})
        try:
            with urllib.request.urlopen(rq, timeout=20) as r:
                u = json.loads(r.read().decode("utf-8"))
        except OSError as e:
            raise RuntimeError("NET " + str(e))
        five, week = u.get("five_hour"), u.get("seven_day")
        if five is None and week is None:
            raise RuntimeError("REPLY " + json.dumps(u)[:150])
        if five:
            out["s5h"], out["s5h_reset"] = five.get("utilization"), five.get("resets_at")
        if week:
            out["week"], out["week_reset"] = week.get("utilization"), week.get("resets_at")
        # Weekly limits of one model (Fable, for one), when the plan has them: m1_*, m2_*.
        k = 0
        for lim in u.get("limits") or []:
            name = ((lim.get("scope") or {}).get("model") or {}).get("display_name")
            if k == 2 or lim.get("kind") != "weekly_scoped" or not name:
                continue
            k += 1
            pct = lim.get("percent_precise")
            out["m%d_name" % k] = name
            out["m%d" % k] = lim.get("percent") if pct is None else pct
            out["m%d_reset" % k] = lim.get("resets_at")
        out["ok"] = True
    except Exception as e:
        out["error"] = " ".join(str(e).split())[:200] or type(e).__name__
    print(json.dumps(out, separators=(",", ":")))


main()
"""#

    static let windows = #"""
# probe_windows.ps1
# Faro: how much of your Claude plan is left, on every computer you use.
#
# Copyright (C) 2026 Gabriel Castiglia. Licensed under the GNU GPL, version 2 only.
# Date: December 14, 2026
# SPDX-License-Identifier: GPL-2.0-only
#
# Runs on the Windows computer whose Claude account is measured: Faro feeds it to
# powershell.exe through standard input, locally or over SSH. It reads the sign-in Claude Code
# keeps on that computer, asks Anthropic for the usage of the plan and prints one line of JSON
# with percentages and reset times only. The token never leaves the computer and nothing is
# written to disk. Plain ASCII on purpose: it travels through a console pipe.
$ErrorActionPreference = 'Stop'
$o = [ordered]@{ ok = $false; host = $env:COMPUTERNAME }
try {
  $dir = $env:CLAUDE_CONFIG_DIR
  if (-not $dir) { $dir = Join-Path ([Environment]::GetFolderPath('UserProfile')) '.claude' }
  $f = Join-Path $dir '.credentials.json'
  if (-not (Test-Path $f)) { throw 'NOLOGIN' }
  $c = (Get-Content -Raw -Encoding UTF8 $f | ConvertFrom-Json).claudeAiOauth
  if (-not $c -or -not $c.accessToken) { throw 'NOLOGIN' }
  $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
  if ([int64]($c.expiresAt / 1000) -lt ($now + 120)) {
    # The access token lasts a few hours. Claude Code renews it itself; this asks it to, in
    # print mode, without the user's settings or hooks and without keeping a session. It is a
    # local command: no model turn, nothing spent from the plan.
    $cl = Join-Path ([Environment]::GetFolderPath('UserProfile')) '.local\bin\claude.exe'
    if (-not (Test-Path $cl)) { $cl = (Get-Command claude -ErrorAction SilentlyContinue).Source }
    if (-not $cl) { throw 'NOCLAUDE' }
    Push-Location ([Environment]::GetFolderPath('UserProfile'))
    try { & $cl -p '/usage' '--setting-sources=' --no-session-persistence 2>&1 | Out-Null } finally { Pop-Location }
    $c = (Get-Content -Raw -Encoding UTF8 $f | ConvertFrom-Json).claudeAiOauth
    if ([int64]($c.expiresAt / 1000) -lt $now) { throw 'EXPIRED' }
  }
  $o.plan = $c.subscriptionType
  $o.tier = $c.rateLimitTier
  if ($c.refreshTokenExpiresAt) { $o.login_ends = [int64]($c.refreshTokenExpiresAt / 1000) }
  # curl.exe over IPv4: a network with a broken IPv6 route made the .NET client wait for its
  # whole timeout. The headers go through standard input, so the token is not on a command line.
  $head = "Authorization: Bearer $($c.accessToken)`nanthropic-beta: oauth-2025-04-20`nUser-Agent: claude-code/2.1"
  $txt = $head | & curl.exe -4 -s -S -m 20 -H '@-' 'https://api.anthropic.com/api/oauth/usage' 2>&1
  if ($LASTEXITCODE -ne 0) { throw ('NET ' + ($txt -join ' ')) }
  $u = ($txt -join "`n") | ConvertFrom-Json
  if ($null -eq $u.five_hour -and $null -eq $u.seven_day) { throw ('REPLY ' + ($txt -join ' ')) }
  if ($u.five_hour) { $o.s5h = $u.five_hour.utilization; $o.s5h_reset = $u.five_hour.resets_at }
  if ($u.seven_day) { $o.week = $u.seven_day.utilization; $o.week_reset = $u.seven_day.resets_at }
  # Weekly limits of one model (Fable, for one), when the plan has them: m1_*, m2_*.
  $k = 0
  foreach ($l in @($u.limits)) {
    if ($k -ge 2 -or -not $l -or $l.kind -ne 'weekly_scoped' -or -not $l.scope.model.display_name) { continue }
    $k++
    $o["m$($k)_name"] = $l.scope.model.display_name
    $o["m$k"] = $l.percent_precise
    if ($null -eq $o["m$k"]) { $o["m$k"] = $l.percent }
    $o["m$($k)_reset"] = $l.resets_at
  }
  $o.ok = $true
} catch {
  $m = ($_.Exception.Message -replace '\s+', ' ')
  $o.error = $m.Substring(0, [Math]::Min(200, $m.Length))
}
[Console]::Out.WriteLine(($o | ConvertTo-Json -Compress))
"""#
}
