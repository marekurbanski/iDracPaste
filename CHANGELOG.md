# Changelog

All notable changes to iDracPaste are listed here.
The build number increases automatically with every build (`./build.sh`).
To see the version you're running, choose **About iDracPaste** from the menu.

## 2.3 – 2026-12-29

### Changed
- **The menu stays open when you change an option**, so you can change several one after another without clicking the
  menu bar icon every time. The check marks change at once. This applies to all the settings:
  delays, *Tab Key Sends*, *Key Layout*, *Hotkey*, the switches, *Launch at Login* and *Updates ▸ Check Automatically*.
- After a change the menu closes by itself when you don't use the mouse or the keyboard for 10 seconds. A click outside
  the menu or Esc closes it right away, as before. Commands and windows close the menu as before.

## 2.2 – 2026-12-23

### Updates
- **Checked every hour.** With *Updates ▸ Check Automatically* (on by default) iDracPaste asks GitHub for a new
  version shortly after it starts and then every hour. Before it was once a day.
- **A window shows what's new.** It opens by itself, with the version you have, the new version and the list of
  changes. It doesn't take the keyboard focus, so it never catches what you type,
  and it waits until iDracPaste finishes typing.
- **Red until you choose.** While a new version is waiting, the menu bar icon blinks red, and so does *Updates* in
  its menu. Closing the window without choosing doesn't stop it. With *Reduce motion* turned on in System Settings it
  stays red instead of blinking.
- **Three choices.** *Update* installs the new version and restarts iDracPaste. *Later* is quiet for a day.
  *Don't Notify Me About This Version* ends the windows and the blinking for that version; the next one is
  announced as usual.
- **Check Now always answers** and also shows a version you didn't want to be notified about.
- **Update to …** is now inside the *Updates* menu, and the list of changes is easier to read.

## 2.1 – 2026-12-20

### Added
- **Updates** in the menu: *Check Now* and *Check Automatically*. A new version can be installed with
  one click, skipped or left for later. It never interrupts typing.

## 2.0 – 2026-12-15

iDracPaste is now a native **macOS menu bar app** with an installer script.

### Added
- Menu bar app (keyboard icon) with a global hotkey (default **⌃⌥⌘V**). No Terminal needed to paste.
- One-step installer: `./build.sh` builds, signs and installs the app into `/Applications`,
  replaces older copies and launches it.
- Stable local code signing, so the Accessibility permission is kept after updates.
- Support for **Polish and other accented characters**, “smart quotes”, long dashes, `…` and
  non-breaking spaces: they are converted to their ASCII equivalents, so the remote console
  receives readable text.
- Better **multi-line text** handling: Windows (CRLF) line endings are normalized, there is
  a configurable delay after each Enter, and the trailing Enter is optional, so the last command
  doesn't run on its own.
- Confirmation dialog for long or multi-line text, with a preview, character and line count,
  estimated time, and a **Type, Don't Ask Again** option.
- Typing can be stopped at any moment with **Esc** or by pressing the hotkey again. It also stops
  automatically when you switch to another app.
- Real key codes with a separate Shift press, for more reliable capital letters and symbols in KVM consoles.
- Settings in the menu: delay between characters, delay after Enter, Tab handling (Tab key, 2 or 4 spaces),
  key layout (US or current Mac layout), hotkey choice, launch at login.
- App icon, About window and automatic build numbering.
- `--dry-run` mode that shows which keys would be sent.

## 1.0 – 2026-12-07

First version: a lightweight Bash script, `idracpaste.sh`.

- Typed the clipboard contents into the active window using AppleScript (System Events).
- Gave you a 5-second countdown to click into the remote console.
- Configurable delay between characters, passed as a command-line argument.
- Handled line breaks as Enter and replaced Tab with spaces.
