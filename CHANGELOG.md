# Changelog

**English** · [Español](CHANGELOG.es.md) · [日本語](CHANGELOG.ja.md)

## 1.2.8 — 2026-12-30

- **A computer ssh has no way to is shown in grey:** if after three failed measurements neither the computer nor the gateway on
  the way answers a ping (a VPN that is disconnected, for example), its clock turns grey, keeps the last numbers and says
  "SSH not reachable", instead of staying with the error. The colours come back with the next answer.
- An answer may say so too, with `"no_ssh":true` next to `"off":true`.

## 1.2.7 — 2026-12-23

- **A computer that is switched off is shown in grey:** after three failed measurements in a row, Faro pings it from the
  last stop before it (this computer, or the jump host ssh goes through) and pings the gateway on the way. If only the
  computer is silent, its clock turns grey, keeps the last numbers and says when they were taken; if the way is silent
  too, the error stays. The colours come back with the next answer.
- An answer may say when its numbers were taken (`"measured"`, in Unix time) and that they belong to a computer that is off
  (`"off":true`), as in Faro for Windows 1.2.6.
- The last numbers of each computer are kept (`last.json`), so they are there when Faro starts again; and after a failure
  that may mean a computer is off, the next tries come one minute apart.

## 1.2.6 — 2026-12-21

- **Session pings keep working after an update:** launchd ties the agent of the pings to the signature of the Faro that
  loaded it, and the kernel refused to start the new build at the hour of the ping (Launch Constraint Violation), so no
  ping went out and nothing said so. Faro now loads the agents again the first time a new build starts.

## 1.2.5 — 2026-12-20

- **Session pings follow Claude's windows to the minute:** a 5-hour window now resets five hours after the message that
  opens it, not at the full hour, and the clock and the suggested times count it that way, as in Faro for Windows and
  Linux.

## 1.2.4 — 2026-12-20

- **Session pings make up for a window opened at another time:** when a ping finds a window open, it
  works out the day that follows and, if one more ping in the minute after that window ends gives the working hours
  more fresh limits than the plan alone, it leaves that ping in a LaunchAgent of its own, which the next ping removes. The log says `open 06:00 retry 06:01`, and the
  Settings show the time of the extra ping. Changing the plan removes it.

## 1.2.3 — 2026-12-16

- A Windows computer reached over SSH is measured with the probe on the ssh command line, no longer on its standard
  input. Over a slow or lossy link (a VPN) the end of that input sometimes never reached PowerShell on the other side,
  and the measurement waited until its time ran out: 12 of 19 tries hung that way, and 0 of 6 on the command line.

## 1.2.2 — 2026-12-14

- The Measure now button is drawn as the usual circular arrow: a circle open at the top right with a solid head.
  Before, its head was two short strokes off the circle.

## 1.2.1 — 2026-12-14

First release for macOS, with the face, themes, texts and session pings of the Linux and Windows versions 1.2.1.

- A desktop widget that shows, for each computer in its list, how much of the Claude plan signed in there has been
  used: the 5-hour session, the week and each model's weekly limit (Fable, for example), with two rings and the times
  of the next resets. It warns three days ahead that the sign-in of Claude Code on a computer is about to end.
- Measures this Mac itself, reading the sign-in of Claude Code from `~/.claude` or the login keychain, and other
  computers (Windows, Linux, macOS) over SSH; the sign-in token never leaves its computer, and only percentages and
  times come back.
- Lives in the menu bar, with no Dock icon unless one of its windows is open: the menu bar icon has the widget's
  menu, and the session's percentage beside it. The widget lives on the desktop of every Space (never over an app in full screen), and can be hidden and shown again.
- Interface in English, Spanish and Japanese; eight themes, the background's opacity, six colour sets, an icon in six
  colours, and the size of the widget on each screen, optionally on every screen.
- **Session pings** from a LaunchAgent: one word to Claude at the times you choose, only when no window is open, and
  never late after the Mac slept.
- Starts at login as a login item of the app; settings in `~/Library/Application Support/Faro`.
- Updates itself from `Faro-<version>-macOS.zip`, checking the author's signature of it with CryptoKit. Signed ad
  hoc: the first time, allow it once in System Settings → Privacy & Security → Open Anyway. Needs macOS 13 or later.
