<p align="center"><img src="assets/icons/faro-blue.png" width="128" alt="Faro"></p>

<h1 align="center">Faro for macOS</h1>
<p align="center"><b>How much of your Claude plan is left, on every computer you use.</b></p>

<p align="center"><b>English</b> · <a href="README.es.md">Español</a> · <a href="README.ja.md">日本語</a></p>

<p align="center"><img src="docs/images/widget_en.png" width="460" alt="The Faro widget with three computers"></p>

Gabriel Castiglia · December 30, 2026 · version 1.2.8 · GPL-2.0-only

> **Made for macOS 13 Ventura or later.** The app is signed ad hoc, not by an Apple developer account, so macOS
> refuses to open it the first time: see [Download and install](#download-and-install).
> Faro is not made or endorsed by Anthropic. It reads the usage through an endpoint that Anthropic does not document
> (the one Claude Code itself uses for `/usage`), which may change or disappear without notice; if it does, Faro
> says so and shows nothing until a new version follows it.

Faro is a small widget for the desktop, written in Swift with AppKit, that shows, for each computer in its list, how
much of the Claude plan signed in there has been used: the 5-hour session, the week, and the weekly limit of a model
when the plan has one (Fable, for example). It measures this Mac directly and other computers over SSH (Linux, macOS
or Windows), every few minutes, and the computers' order on the widget is yours to choose. Its interface is in
English, Spanish and Japanese, in eight colour themes. *Faro* is Spanish for lighthouse. Linux and Windows versions:
[github.com/Gabriel-Castiglia/faro-linux](https://github.com/Gabriel-Castiglia/faro-linux) and
[github.com/Gabriel-Castiglia/faro-windows](https://github.com/Gabriel-Castiglia/faro-windows).

## What the widget shows

- **One block per computer**, in the order of the list in Settings: its name and its plan (Pro, Max 5x, Team 5x...).
- **Session 5 h:** how much of the current 5-hour window has been used, and when it resets. "no session open" when
  no window is running.
- **Week:** how much of the weekly limit has been used, and when it resets.
- **A row for each model with a weekly limit of its own**, when the plan has one: Fable, for example.
- **The two rings:** the week outside, the session inside, with the session's percentage in the middle. Green below
  50 %, amber from 50 %, red from 80 %.
- **The status line:** when the numbers were measured; why the last measurement failed (the numbers above are then the
  last good ones); and, three days ahead, that the sign-in of Claude Code on that computer is about to end, with what
  to run there (`claude auth login`). A computer that is switched off turns grey and keeps its last numbers: that is what
  it shows when three measurements in a row fail and it does not answer a ping, but the way to it does. If the way does
  not answer either (a VPN that is disconnected), the clock turns grey too and says "SSH not reachable".
- **The pings' badge**, in the header: a green dot and the time of the next session ping (with its day when it is
  not today), or a grey dot and "ping off". A click on it opens [Session pings](#session-pings).
- **The header:** Measure now, Settings, Hide and Quit Faro. Hovering a button names it.

The widget can be dragged anywhere: anywhere but a button moves it, and Faro opens there the next time. It lives on
the desktop, just above its icons, on every Space: under the other windows, and never over an app in full screen
("Keep the widget above other windows" keeps it on the Space it is on). A right click opens its menu (Measure now, Settings…, Session pings…, Theme, Icon, Language, Reset position,
Check for updates, About Faro, Quit Faro).

Faro has no Dock icon while only the widget is open: it lives in the menu bar. It shows in the Dock and the app
switcher while Settings, Session pings or About is open.

- **The menu bar icon** opens the same menu, with **Show the widget** first. Beside the icon, the session's
  percentage of the first computer on the list (Settings can turn it off).
- **Hide** (the – button) leaves only the menu bar icon; **Show the widget** brings the widget back, and so does
  opening Faro again from Finder or Launchpad while it runs.
- Only one Faro runs at a time: starting it again, from Finder, Launchpad or Terminal, shows the one running.

## Download and install

- **The app:** `Faro-<version>-macOS.zip` from [Releases](https://github.com/Gabriel-Castiglia/faro-macos/releases/latest).
  Open the zip and move **Faro.app** to Applications.
- **The first time:** the app is signed ad hoc, not by an Apple developer account, so macOS refuses to open it.
  Double-click Faro.app once and close the warning; then, in System Settings → Privacy & Security, click
  **Open Anyway** next to the line about Faro and confirm. That is needed once. Or, in Terminal:

  ```sh
  xattr -dr com.apple.quarantine /Applications/Faro.app
  ```

- **Start it with the session:** Settings → "Start Faro when I log in" (on by default). It is a login item of the app
  itself, listed in System Settings → General → Login Items.
- **Uninstall:** turn off the session pings (this removes their LaunchAgent) and "Start Faro when I log in", quit Faro
  and move Faro.app to the Trash. Your settings (`~/Library/Application Support/Faro`) stay; delete that folder to
  remove them too.
- **From the source:** [build it](#build) with Xcode.
- **User guides** (PDF; Word in [`docs/`](docs)): [English](docs/faro_guide_en.pdf) ·
  [Español](docs/faro_guide_es.pdf) · [日本語](docs/faro_guide_ja.pdf).

## Computers

The first start shows this Mac, under its name. **Settings → Add…** adds another computer; **Edit…** (or a double
click) changes one; **Move up** and **Move down** set the order on the widget; **Remove** takes one off the list,
after asking.

<p align="center"><img src="docs/images/settings_en.png" width="560" alt="The Settings window"></p>

<p align="center"><img src="docs/images/editor_en.png" width="460" alt="Editing a computer reached over SSH"></p>

- **This computer:** Faro measures this Mac itself; no python3 is needed here. Claude Code must be signed in here with
  a Claude account (Pro, Max or Team), as `claude` does when you sign in with your subscription.
- **Another computer, over SSH:** its name or IP address, the user (empty: yours), the port and a key file (empty:
  your usual key; **Browse…** opens `~/.ssh`). Faro uses `/usr/bin/ssh`, with a key that has no passphrase or one
  already loaded in ssh-agent: `ssh user@computer` must already log in without asking anything. The first connection
  to a computer records its host key, and a key that changes later is refused. That computer needs Claude Code signed
  in, and python3 when it is Linux or macOS; a Windows computer needs its OpenSSH server.
- **Its system:** "Find out by itself" asks the computer once while Faro runs; Windows, or Linux or macOS, skips that.
- **Test** measures with what the window holds now, before it is saved, and says what came back or why it failed.

## Settings

The windows of Settings, of a computer and of Session pings can be resized from any border or corner: from their
normal size (never smaller, so no text is cut) up to about a third larger, and never past the screen they are on.

| Setting | What it does |
|---|---|
| Language | English, Japanese or Spanish, at once. Also in the menu. The first start takes the language of macOS. |
| Theme | Night, Ocean, Retro and High contrast (dark), Paper, Sand, Retro and High contrast (light). The two High contrast themes are solid black or white, with full-strength text and bright colours. The two Retro themes look like the screen of an old handheld console: hard pixels, a monospaced font and bars made of blocks. Also in the menu. |
| Background | How much of the desktop shows through the widget: As the theme (slightly see-through), Solid, or an opacity from 90 % down to 30 %. It changes at once. |
| Colours | The three colours of low, middle and high use: As the theme, or one of six sets (green · yellow · red, blue · yellow · red, blue · orange · red, cyan · yellow · magenta, teal · orange · pink, purple · orange · red). Retro dark takes its tint from the first colour, and is blue unless another set is chosen. |
| Measure every | 1, 2, 5, 10, 15, 30 or 60 minutes. Measure now measures at any time. |
| Icon | The colour of the icon tile Faro shows in the Dock, in About and in its messages: night, blue, teal, amber, red or purple. The app's icon in Finder stays blue. |
| Size on screen, Size | The size of the widget on each screen, from 75 % to 200 %: choose the screen (the widget's own comes first), then its size. It changes at once; each copy on another screen has the size chosen for its own screen. |
| Start Faro when I log in | Makes Faro a login item. |
| Keep the widget above other windows | Off: the widget stays on the desktop, under the other windows. On: above them, on the Space it is on. |
| Show the widget on every screen | A copy of the widget on each of the other screens. Each copy can be dragged on its own, and Faro remembers where it was left on each screen; a copy appears at once on a screen that is connected later. |
| Show the session's percentage in the menu bar | The session of the first computer beside the menu bar icon (on by default). |
| Look for new versions of Faro once a day | See [Updates](#updates). |
| Reset position | Puts the widget (and each copy) back near the top right corner of its screen, for one lost out of sight. Also in the menu. |

<p align="center"><img src="docs/images/themes_en.png" width="620" alt="The eight themes: Night, Ocean, Paper, Sand, Retro dark, Retro light, High contrast black and High contrast white"></p>

The icon in six colours, each also at 256 px in [`assets/icons`](assets/icons) (`faro-<colour>.png`) for anyone who
wants to use it:

<p align="center"><img src="docs/images/icon_palette.png" width="620" alt="The icon in its six colours"></p>

## Session pings

The 5-hour window of the plan opens with the first message and resets five hours later, to the minute.
**Session pings…** (in Settings and in the menu) sends that first message at times you choose, so that the windows
open before your day and reset inside it: each reset brings a fresh limit.

<p align="center"><img src="docs/images/pings_en.png" width="620" alt="The Session pings window, with its clock"></p>

- **Open the 5-hour windows at set times, from this computer** turns it on; when there are no times yet, Faro
  suggests them for your hours.
- **Days** and **Your hours**: the days the pings run and the hours you work.
- **Pings:** up to six times. Each line names the window it opens and how much of it falls in your hours; a ping that
  comes while a window is already open says it sends nothing. The time box under the list, with **Add**, adds a ping at
  any minute; **Remove** takes off the one selected. **Suggest** makes the first window reset one hour into your day
  and puts each next ping a minute or more after a reset: for 09:00 to 18:00, 05:00, 10:01 and 15:03, which give
  three fresh limits instead of two.
- **The clock** shows a day, midnight at the top: the green band is your hours, and inside it the 5-hour windows, each
  in its colour, bright where it covers your hours; grey is a window your own first message opens. The red hand, and the
  time in red under the counts, are this Mac's clock, which the pings follow. In the middle, how many fresh limits your
  hours get with the pings, and without them. Drag a dot to move its ping (in steps of five minutes), drag an end of
  the green band to change your hours, and double-click the clock to add a ping.
- **OK** keeps the plan and writes a LaunchAgent
  (`~/Library/LaunchAgents/io.github.gabriel-castiglia.faro.pings.plist`) that launchd runs at each time, starting
  Faro with `--ping`, while the Mac is on and awake. The LaunchAgent points at Faro.app where it is when you press OK:
  after moving the app, open Session pings and press OK again.
- **A ping the Mac slept through is not sent:** launchd runs it when the Mac wakes, but a ping more than ten minutes
  after its time sends nothing, since it would open the window at the wrong hour.
- **Each ping first measures this Mac** and sends nothing when a window is already open, so two computers signed in to
  the same account never send it twice. Otherwise it runs `claude -p hi --model haiku`: one word, with the smallest
  model. Faro looks for `claude` in `~/.local/bin`, `~/.claude/local`, `/opt/homebrew/bin`, `/usr/local/bin` and the
  PATH.
- **When the window it finds open ends at an awkward time**, the ping works out the day that follows, counting a
  window from your first message at any time of the working hours. If one more ping, in the minute after that window
  ends, gives the working hours more fresh limits than the plan alone, it leaves it in a LaunchAgent of its own
  (`io.github.gabriel-castiglia.faro.pings.once`) that the next ping removes. Changing the plan removes it. The log
  then says `open 06:00 retry 06:01`, and the Settings show that time.
- Under the help text, whether the pings are scheduled with launchd, and the last ping
  (`~/Library/Application Support/Faro/pings.log`): sent, nothing sent because a window was open until a given time,
  not sent because the Mac was asleep, or failed and why. Turning the pings off removes the LaunchAgent; turn them off
  before deleting Faro.

## Privacy and how Faro measures

- Each computer measures **its own** Claude account, and only **percentages and times** come back. The sign-in token
  never leaves its computer, and nothing is written there.
- **This Mac:** Faro reads the sign-in of Claude Code from `~/.claude/.credentials.json` or, when that file is not
  there, from the login keychain (the item *Claude Code-credentials*, through `/usr/bin/security`), and asks
  `api.anthropic.com` for the usage itself.
- **Other computers:** Faro sends them a short script (Python for Linux and macOS, PowerShell for Windows) over the
  standard input of ssh; the script reads the sign-in of Claude Code on that computer (`.credentials.json` in
  `~/.claude`, or the macOS keychain), asks `api.anthropic.com` for the usage from there, and sends back one line of
  JSON.
- When the token is about to expire, it is renewed the way Claude Code does, by running `claude -p /usage` on that
  computer (a local command that spends nothing from the plan).
- Measuring spends nothing from the plan. Session pings, when turned on, are the only messages Faro sends to
  Claude: one word each, through Claude Code, and only when no window is open. Faro talks to no other server, except
  GitHub for the update check if you allow it, which asks only for the latest release.
- `~/Library/Application Support/Faro/faro.json`, readable by your user only, keeps the settings and the list of
  computers (names, addresses, users, ports and the paths of key files; never a key, a password or a token).

## Updates

- **Check for updates** in the menu asks GitHub for the latest release. The first start asks "Look for new versions of
  Faro?": with **Yes, once a day** (Settings can change it), Faro does it by itself once a day.
- When the release is newer, one question: **Update now**, **What's new** (opens the release page) or **Later**.
- **Update now** downloads `Faro-<version>-macOS.zip` and the author's signature of it,
  `Faro-<version>-macOS.zip.sig` (ECDSA P-256, checked with CryptoKit against two keys built into Faro); a file the
  signature does not validate is deleted and never opened. The new Faro.app, once Faro has checked that it is Faro of
  that version, takes the place of this one, starts, and says whether the update worked.
- Faro can replace itself only when it can write to the folder Faro.app is in (Applications, for an administrator);
  otherwise it offers the download page and asks to move Faro to Applications.

## Command line

The program inside the app takes options, for example `/Applications/Faro.app/Contents/MacOS/Faro --version`.

| Option | What it does |
|---|---|
| `--lang=en`, `ja` or `es` | The language of the interface, kept in `faro.json`. |
| `--theme=night`, `ocean`, `paper`, `sand`, `retro-dark`, `retro-light`, `contrast-black` or `contrast-white` | The theme, kept in `faro.json`. |
| `--opacity=<percent>` | The background's opacity, from 20 to 100 (solid); `0` goes back to the theme's. Kept in `faro.json`. |
| `--colours=<n>` | The colour set, 1 to 6 in the order of Settings; `0` goes back to the theme's. Kept in `faro.json`. |
| `--settings` | Opens the Settings window as Faro starts. |
| `--demo` | Shows three invented computers with invented numbers, beside a Faro that may already be running; measures and saves nothing. The pictures of this README are taken with it. |
| `--picture=FILE` | Draws the widget with the invented computers of `--demo` into a PNG at twice the size, and exits. |
| `--ping` | Measures this Mac and, when no 5-hour window is open, sends the session ping; writes the result to `pings.log`. The LaunchAgent runs it. |
| `--probe` | Measures this Mac and prints the answer as the scripts of the other computers print it: one line of JSON. |
| `--selftest` | Checks without a window the reading of the probes' answers, times, plan names, ssh names and commands, the session pings' windows, their LaunchAgent and log, the sizes of the windows, the settings file, the versions, the release data, the signatures and the texts of the three languages. Exit code = failures. |
| `--version` | Prints the version and exits. |

<!-- end of the user guide -->

## Build

Needs Xcode 15 or later (or its Command Line Tools, with Swift 5.9 or later). Built and tried on macOS 27.2.1 on Apple
silicon with Swift 6.4.2; the zip of each release holds one app for Apple silicon and Intel.

```sh
make            # swift build
make check      # Probes.swift up to date, and the self-test of FaroCore
make app        # -> out/Faro.app and out/Faro-<version>-macOS.zip
make guides     # the user guides (needs python-docx and LibreOffice)
```

`make app` builds Faro.app for Apple silicon and Intel when Xcode can build both (otherwise for this Mac), signs it
ad hoc, runs its self-test and packs the zip the updater downloads; the zip is then signed with the author's key as
`<zip>.sig`. The version is written only in `Sources/FaroCore/Version.swift`; `tools/make_app.sh` (for `Info.plist`)
and the guides read it from there. The two probes (`probes/probe_posix.py`, `probes/probe_windows.ps1`) are built into
the program by `tools/embed_probes.py`, which writes `Sources/FaroCore/Probes.swift`. On Linux, `swift build` builds
only FaroCore and `faro-selftest` (`swift run faro-selftest`).

## Checks

| Check | What it proves |
|---|---|
| `Faro --selftest` (or `swift run faro-selftest`) | The parts that need no network and no window: the probes' answers (good ones, model limits, no session, errors) and this Mac's own answer, ISO times with offsets, plan names, the system of a computer, the names allowed on an ssh command line (no option can be slipped in), the session pings (suggested times, windows, the next ping, a late one, the LaunchAgent, the log), the largest size of a window, the settings file, version comparison, the release JSON, the author's signature (a known signature by each key, and a changed byte refused), and every text in the three languages with the same formats. |
| `tools/embed_probes.py --check` | `Sources/FaroCore/Probes.swift` holds the probes of `probes/` as they are now. |
| `codesign --verify` | Run by `make app`: the ad hoc signature of Faro.app. |

## Licence

Free software under the **GNU General Public License, version 2 only** (GPL-2.0-only), with no warranty — see
[`LICENSE`](LICENSE). © 2026 Gabriel Castiglia. Swift with AppKit, no third-party code.
Icon: a lighthouse drawn for Faro (2026), under the GPL-2.0 like the rest.
