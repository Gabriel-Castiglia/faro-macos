# Changelog

**English** · [Español](CHANGELOG.es.md) · [日本語](CHANGELOG.ja.md)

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
