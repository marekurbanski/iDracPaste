<p align="center">
  <img src="docs/icon.png" width="128" alt="iDracPaste icon">
</p>

<h1 align="center">iDracPaste</h1>

<p align="center">
  Paste your clipboard into remote consoles where <b>Ctrl+V doesn't work</b> –
  iDRAC, iLO, ESXi, Proxmox, IPMI KVM, noVNC and similar.
</p>

---

Web-based server consoles (Dell iDRAC, HPE iLO, VMware ESXi, Proxmox VE, Supermicro IPMI, …)
forward **key presses** to the server, not text, so pasting simply does nothing. You end up
retyping long commands, passwords or config files character by character.

**iDracPaste** is a small macOS menu bar app that does the typing for you: copy text, click
into the console, press a hotkey, and the clipboard is typed in as real keystrokes.

<p align="center">
  <img src="screenshots/main_menu.png" width="369" alt="iDracPaste menu">
</p>

## Features

- Lives in the menu bar, triggered by a global hotkey (default **⌃⌥⌘V**).
- Sends real key codes with a proper Shift press, which is what KVM consoles expect.
- Safe by design:
  - stops immediately when you press **Esc**, press the hotkey again, or switch to another app,
    so keystrokes never end up in the wrong window,
  - waits until you release the hotkey modifiers before typing,
  - optionally asks for confirmation before multi-line or long text, with a preview,
    character count and estimated time,
  - doesn't send the trailing Enter by default, so the last command is not executed automatically,
  - never writes the clipboard to disk.
- Converts “smart quotes”, dashes, non-breaking spaces and accented letters (ą → a, é → e)
  to plain ASCII, because remote consoles can't type them. Anything that still can't be typed
  (emoji, control characters) is skipped and listed before typing.
- Adjustable typing speed, delay after Enter, Tab handling (Tab key, 2 or 4 spaces)
  and key layout (US positions or your current Mac layout).
- Optional launch at login.
- Tells you about new versions and installs them from the menu.

## Requirements

- macOS 13 Ventura or newer (Apple Silicon or Intel)
- Xcode Command Line Tools (no full Xcode needed)

## Installation

1. **Install the Command Line Tools** (skip if you already have them):

   ```bash
   xcode-select --install
   ```

2. **Download the project:**

   ```bash
   git clone https://github.com/marekurbanski/iDracPaste.git
   cd iDracPaste
   ```

   Or click **Code → Download ZIP** on GitHub, unpack it, and open Terminal in that folder.

3. **Build and install:**

   ```bash
   ./build.sh
   ```

   The script compiles the app, installs it to `/Applications/iDracPaste.app`, removes any
   older copies and launches it. A keyboard icon appears in the menu bar.

4. **Allow Accessibility access** (one time only). macOS asks for it on first launch, or go to
   **System Settings → Privacy & Security → Accessibility** and turn on **iDracPaste**.
   Without it, macOS won't let the app send keystrokes.

That's it.

### Updating

*Updates ▸ Check Now* in the menu asks GitHub for the newest [release](https://github.com/marekurbanski/iDracPaste/releases).
With *Check Automatically* (on by default) iDracPaste also checks by itself shortly after it starts and then every hour.
When there is a new version, a window shows what's new. Until you choose something there, the menu bar icon and
*Updates* in the menu blink red:

<p align="center">
  <img src="screenshots/update_menu.png" width="370" alt="iDracPaste: a new version is waiting">
  &nbsp;
  <img src="screenshots/update_window.png" width="430" alt="iDracPaste: what's new">
</p>

- **Update** - downloads the source code of that release, builds it on your Mac and restarts the app. It is
  signed with the same local certificate, so macOS keeps the permissions, and your settings stay. If
  something goes wrong, the old version stays (the log is `~/Library/Logs/iDracPaste-update.log`);
- **Later** - quiet for a day (or until a restart), then it asks again;
- **Don't Notify Me About This Version** - you won't be told about this version again, only about a newer one.
  *Check Now* still shows it. To never be told about any version, turn off *Check Automatically*.

Just closing the window doesn't stop the blinking: it reminds you until you choose.

The check only reads the public release page on GitHub; nothing about you or your settings is sent.

You can also update by hand:

```bash
cd iDracPaste
git pull
./build.sh
```

Every build is signed with the same local certificate, so macOS treats a new version as the
same app and **keeps the Accessibility permission**.

### Versions

The current version is in the [`VERSION`](VERSION) file. `build.sh` adds a build number that
increases with every build, and **About iDracPaste** in the menu shows both,
e.g. *Version 2.1 (build 17)*. See [CHANGELOG.md](CHANGELOG.md) for the history of changes.

## Usage

1. Copy text (⌘C).
2. Click into the remote console window.
3. Press **⌃⌥⌘V** and release the keys.

While typing, the menu bar icon shows progress in percent. To stop, press **Esc** or the hotkey
again, or switch to another app.

You can also choose **Type Clipboard in 5 Seconds…** from the menu.
It gives you 5 seconds to click into the console.

### Settings (menu bar icon)

The menu stays open when you change a setting, so you can change several at once. After a change it closes by itself
when you don't use the mouse or the keyboard for 10 seconds.

| Option | Default | Notes |
|---|---|---|
| Delay Between Characters | 50 ms | Increase to 80–120 ms if the console drops characters or capital letters |
| Delay After Enter | 500 ms | Time for the remote shell to process a line |
| Tab Key Sends | 2 spaces | A real Tab triggers shell completion; pick "Tab key" for Makefiles |
| Key Layout | US | Servers usually use a US layout. "Current Mac keyboard layout" helps with consoles such as noVNC |
| Convert “ ” – … é ü to ASCII | on | Smart quotes, dashes, `…`, accented letters → ASCII |
| Don't Send Trailing Enter | on | The last line waits for you to press Enter |
| Confirm Long / Multi-line Text | on | Shows a preview first. The dialog's **Type, Don't Ask Again** button switches it off |
| Hotkey | ⌃⌥⌘V | Also ⌃⇧⌘V, ⌃⌥V or F13 |
| Launch at Login | off | |
| Updates ▸ Check Automatically | on | Checks GitHub for a new version every hour; *Check Now* checks right away |

## Tips and limitations

- **Every line runs as soon as Enter is sent.** If a command asks something (sudo password,
  `[Y/n]`), the following lines are typed as the answer. For longer scripts, type
  `cat > /tmp/script.sh <<'EOF'` on the server first, then paste, then finish with `EOF`.
- In **vim** on the server, run `:set paste` first, or auto-indent will stack up.
- Switching tabs *inside the same browser* is not detected, because it's still the same app.
- Some newer iDRAC9 firmware versions have their own "Virtual Clipboard" in the HTML5 console.
  Check whether your version has it.

## Troubleshooting

**The app keeps asking for Accessibility although it is enabled.**
In *System Settings → Privacy & Security → Accessibility* select iDracPaste, remove it with
**–**, add `/Applications/iDracPaste.app` again with **+**, then choose **Restart iDracPaste**
from the app menu.

**`./build.sh` stops with "Operation not permitted" when copying to /Applications.**
Allow your terminal app in *System Settings → Privacy & Security → App Management* and run
`./build.sh` again.

**The project is in an iCloud Drive folder (e.g. Documents).** That's fine. The script always
builds in a temporary folder outside the project, because iCloud Drive adds file attributes that
break code signing.

**Characters are mixed up (e.g. `y`/`z`, symbols).** The server uses a different keyboard layout.
Set it to US on the server, or change **Key Layout** in the menu.

**Characters are missing.** Increase the delay between characters.

**Dry run.** To see which keys would be sent, without typing anything:

```bash
pbpaste | /Applications/iDracPaste.app/Contents/MacOS/IDracPaste --dry-run
```

## Uninstall

```bash
pkill -x IDracPaste
rm -rf /Applications/iDracPaste.app
rm -rf ~/Library/Application\ Support/iDracPaste
defaults delete local.idracpaste
tccutil reset Accessibility local.idracpaste
```

## How it works

- The hotkey is registered with Carbon `RegisterEventHotKey`. It needs no special permission
  and never reaches the browser.
- Each character is mapped to a physical key code (US layout by default) and posted as
  `CGEvent` key down / key up. Shift is sent as a separate key press.
- Text preparation (line endings, ASCII folding, Tab handling) happens before typing, so the
  confirmation dialog shows exactly what will be sent.

### Code signing

On the first run `build.sh` creates a self-signed certificate called "iDracPaste Local Code
Signing" in its own keychain file, `~/Library/Application Support/iDracPaste/signing.keychain-db`.
This certificate is not added to your login keychain and not marked as trusted, because neither
is needed for signing. A stable signature lets macOS keep the Accessibility permission across
rebuilds.

The password of that keychain is stored in `build.sh`. In theory, another program running under
your account could use it to sign code as "iDracPaste" and inherit its Accessibility permission.
If that matters to you, delete the folder above after building. You'll just need to grant the
permission again after the next build.

## Project structure

```
App/Sources/        Swift sources (menu bar app, hotkey, key mapping, typing engine)
App/Resources/      App icon
App/Info.plist
docs/icon.png       Icon shown in this README
tools/make-icon.*   Icon generator (./tools/make-icon.sh → AppIcon.icns + docs/icon.png)
tools/release.sh    Publishes a new version on GitHub
build.sh            Build, sign and install script
VERSION             Release version (edit by hand for a new release)
BUILD_NUMBER        Build counter (increased automatically by build.sh)
CHANGELOG.md        History of changes
```

## Author

**Marek**
e-mail: [marek@www2.pl](mailto:marek@www2.pl)
GitHub: [github.com/marekurbanski](https://github.com/marekurbanski)

If this saved you some typing, a ⭐ on GitHub is appreciated. Bug reports and pull requests are welcome.

## License

[MIT](LICENSE) © 2026 Marek
