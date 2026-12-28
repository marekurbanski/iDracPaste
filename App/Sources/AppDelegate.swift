import AppKit
import Carbon
import ServiceManagement

/// Menu item that runs a closure.
final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(_ title: String, checked: Bool = false, enabled: Bool = true, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
        state = checked ? .on : .off
        isEnabled = enabled
    }

    required init(coder: NSCoder) { fatalError("init(coder:) not supported") }

    @objc private func fire() { handler() }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settings = Settings.shared
    private let typer = Typer()
    private let aboutWindow = AboutWindow()
    private let updater = Updater(name: "iDracPaste", repo: "marekurbanski/iDracPaste", script: "build.sh")
    private var statusItem: NSStatusItem!
    private var hotKey: HotKey?
    private var targetApp: NSRunningApplication?
    private var escMonitor: Any?
    private var activationObserver: NSObjectProtocol?
    private var countdownTimer: Timer?

    private var busy: Bool { typer.isRunning || countdownTimer != nil }

    // MARK: - Start

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.imagePosition = .imageLeft
        setIdle()

        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        statusItem.menu = menu

        registerHotKey()
        updater.isBusy = { [weak self] in self?.busy ?? false }
        updater.onBlink = { [weak self] in self?.drawIcon() }
        updater.start()

        if !AXIsProcessTrusted() {
            // Shows the system prompt asking for Accessibility access.
            let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        }
    }

    // MARK: - Menu bar

    private func setIdle() {
        drawIcon()
        statusItem.button?.title = ""
    }

    /// Red when an update is waiting (the updater makes it blink).
    private func drawIcon() {
        guard let image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "iDracPaste") else { return }
        image.isTemplate = true
        statusItem.button?.image = updater.isRed
            ? Updater.tinted(image, .systemRed, description: "iDracPaste - update available") : image
    }

    private func setStatus(_ text: String) {
        statusItem.button?.title = " " + text
    }

    private func flashStatus(_ text: String) {
        setStatus(text)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, !self.busy else { return }
            self.setIdle()
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let info = NSMenuItem(title: hotKeyLine, action: nil, keyEquivalent: "")
        StickyMenu.onChange = { [weak self, weak info] in self.map { info?.title = $0.hotKeyLine } }
        info.isEnabled = false
        menu.addItem(info)

        menu.addItem(ClosureMenuItem("Type Clipboard in 5 Seconds…", enabled: !busy) { [weak self] in
            self?.startCountdown()
        })
        menu.addItem(ClosureMenuItem("Stop Typing (Esc)", enabled: busy) { [weak self] in
            self?.cancelAll("Stopped from the menu.")
        })
        menu.addItem(.separator())

        menu.addItem(submenu("Delay Between Characters", Settings.charDelayOptions.map { ms in
            StickyMenuItem("\(ms) ms", isOn: { [settings] in settings.charDelayMs == ms }) { [weak self] in
                self?.settings.charDelayMs = ms
            }
        }))
        menu.addItem(submenu("Delay After Enter", Settings.newlineDelayOptions.map { ms in
            StickyMenuItem("\(ms) ms", isOn: { [settings] in settings.newlineDelayMs == ms }) { [weak self] in
                self?.settings.newlineDelayMs = ms
            }
        }))
        menu.addItem(submenu("Tab Key Sends", TabMode.allCases.map { mode in
            StickyMenuItem(mode.title, isOn: { [settings] in settings.tabMode == mode }) { [weak self] in
                self?.settings.tabMode = mode
            }
        }))
        menu.addItem(submenu("Key Layout", LayoutMode.allCases.map { mode in
            StickyMenuItem(mode.title, isOn: { [settings] in settings.layoutMode == mode }) { [weak self] in
                self?.settings.layoutMode = mode
            }
        }))
        menu.addItem(StickyMenuItem("Convert “ ” – … é ü to ASCII", isOn: { [settings] in settings.asciiFold }) { [weak self] in
            guard let self else { return }
            self.settings.asciiFold.toggle()
        })
        menu.addItem(StickyMenuItem("Don't Send Trailing Enter", isOn: { [settings] in settings.stripTrailingNewline }) { [weak self] in
            guard let self else { return }
            self.settings.stripTrailingNewline.toggle()
        })
        menu.addItem(StickyMenuItem("Confirm Long / Multi-line Text", isOn: { [settings] in settings.confirmLong }) { [weak self] in
            guard let self else { return }
            self.settings.confirmLong.toggle()
        })
        menu.addItem(submenu("Hotkey", HotKeyPreset.all.map { preset in
            StickyMenuItem(preset.title, isOn: { [settings] in settings.hotKey.id == preset.id }) { [weak self] in
                self?.settings.hotKey = preset
                self?.registerHotKey()
            }
        }))
        menu.addItem(.separator())

        menu.addItem(StickyMenuItem("Launch at Login", isOn: { SMAppService.mainApp.status == .enabled }) { [weak self] in
            self?.toggleLaunchAtLogin()
        })
        if AXIsProcessTrusted() {
            let ok = NSMenuItem(title: "Accessibility access: granted", action: nil, keyEquivalent: "")
            ok.isEnabled = false
            menu.addItem(ok)
        } else {
            menu.addItem(ClosureMenuItem("⚠︎ Grant Accessibility Access…") { [weak self] in
                self?.openAccessibilitySettings()
            })
        }
        menu.addItem(.separator())
        updater.addMenuItems(to: menu)
        menu.addItem(ClosureMenuItem("About iDracPaste") { [weak self] in self?.showAbout() })
        menu.addItem(ClosureMenuItem("Restart iDracPaste") { [weak self] in self?.relaunch() })
        menu.addItem(ClosureMenuItem("Quit iDracPaste") { NSApp.terminate(nil) })
    }

    private var hotKeyLine: String { "\(settings.hotKey.title) – type clipboard into the active window" }

    private func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let sub = NSMenu(title: title)
        sub.autoenablesItems = false
        items.forEach(sub.addItem)
        item.submenu = sub
        return item
    }

    // MARK: - Hotkey

    private func registerHotKey() {
        hotKey?.unregister()
        hotKey = nil
        let preset = settings.hotKey
        hotKey = HotKey(keyCode: preset.keyCode, modifiers: preset.modifiers) { [weak self] in
            self?.hotKeyPressed()
        }
        if hotKey == nil {
            StickyMenu.whenClosed { [weak self] in
                self?.showAlert("Can't register the hotkey \(preset.title)",
                                "Another app is probably using it. Choose a different hotkey in the iDracPaste menu.")
            }
        }
    }

    private func hotKeyPressed() {
        if busy {
            cancelAll("Stopped by pressing the hotkey again.")
            return
        }
        guard let front = NSWorkspace.shared.frontmostApplication,
              front.processIdentifier != getpid() else {
            NSSound.beep()
            return
        }
        begin(target: front)
    }

    private func startCountdown() {
        guard !busy else { return }
        var remaining = 5
        setStatus("\(remaining)")
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            remaining -= 1
            if remaining > 0 {
                self.setStatus("\(remaining)")
                return
            }
            timer.invalidate()
            self.countdownTimer = nil
            self.setIdle()
            guard let front = NSWorkspace.shared.frontmostApplication,
                  front.processIdentifier != getpid() else {
                NSSound.beep()
                return
            }
            self.begin(target: front)
        }
    }

    private func cancelAll(_ reason: String) {
        if let timer = countdownTimer {
            timer.invalidate()
            countdownTimer = nil
            setIdle()
        }
        typer.cancel(reason)
    }

    // MARK: - Typing

    private func begin(target: NSRunningApplication) {
        guard ensureAccessibility() else { return }

        guard let raw = NSPasteboard.general.string(forType: .string), !raw.isEmpty else {
            showAlert("The clipboard is empty", "Copy some text (⌘C) and try again.", returnTo: target)
            return
        }

        let keymap = KeyMap.build(settings.layoutMode)
        let prepared = TextPrep.prepare(raw, keymap: keymap, settings: settings)

        guard !prepared.text.isEmpty else {
            showAlert("Nothing to type",
                      "None of the characters in the clipboard can be sent as a key press.", returnTo: target)
            return
        }

        let long = prepared.newlineCount > 0 || prepared.text.count > 300
        let askBecauseLong = settings.confirmLong && long
        if !prepared.skipped.isEmpty || askBecauseLong {
            guard confirm(prepared, target: target, offerDontAskAgain: askBecauseLong) else {
                reactivate(target)
                return
            }
            reactivate(target)
            waitUntilFront(target) { [weak self] ok in
                guard let self else { return }
                if ok {
                    self.startTyping(prepared, keymap: keymap, target: target)
                } else {
                    self.showAlert("Couldn't switch back to “\(target.localizedName ?? "?")”",
                                   "Click into the console window and press the hotkey again.")
                }
            }
        } else {
            startTyping(prepared, keymap: keymap, target: target)
        }
    }

    private func startTyping(_ prepared: PreparedText, keymap: [Character: KeyStroke], target: NSRunningApplication) {
        targetApp = target
        installGuards()
        setStatus("0%")
        let config = Typer.Config(charDelay: Double(settings.charDelayMs) / 1000,
                                  newlineDelay: Double(settings.newlineDelayMs) / 1000,
                                  keymap: keymap)
        typer.start(prepared.text, config: config, progress: { [weak self] done, total in
            guard let self, self.typer.isRunning else { return }
            self.setStatus("\(done * 100 / max(total, 1))%")
        }, completion: { [weak self] outcome in
            self?.finish(outcome)
        })
    }

    private func finish(_ outcome: TypingOutcome) {
        removeGuards()
        targetApp = nil
        setIdle()
        switch outcome {
        case .finished:
            flashStatus("✓")
        case .cancelled(let reason):
            NSSound.beep()
            showAlert("Typing stopped", reason + "\n\nPart of the text may already have been typed.")
        }
    }

    /// Stop on Esc or when the active app changes (so keystrokes never go to another window).
    private func installGuards() {
        escMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == UInt16(kVK_Escape) {
                self?.typer.cancel("Stopped with the Esc key.")
            }
        }
        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let self,
                  let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.processIdentifier != self.targetApp?.processIdentifier else { return }
            self.typer.cancel("The active app changed to “\(app.localizedName ?? "?")”, so typing was stopped.")
        }
    }

    private func removeGuards() {
        if let m = escMonitor { NSEvent.removeMonitor(m) }
        escMonitor = nil
        if let o = activationObserver { NSWorkspace.shared.notificationCenter.removeObserver(o) }
        activationObserver = nil
    }

    // MARK: - Dialogs

    private func confirm(_ p: PreparedText, target: NSRunningApplication, offerDontAskAgain: Bool) -> Bool {
        activateSelf()
        let alert = NSAlert()
        alert.messageText = "Type \(p.text.count) characters into “\(target.localizedName ?? "?")”?"

        var info: [String] = []
        info.append("Lines: \(p.lineCount) · estimated time: \(formatDuration(estimate(p)))")
        if p.newlineCount > 0 {
            info.append("⚠︎ Each line runs as soon as Enter is sent. If a command asks something (sudo, password, [Y/n]), the following lines will be typed as the answer.")
        }
        if !p.skipped.isEmpty {
            let list = p.skipped.prefix(20).map(describe).joined(separator: " ")
            info.append("⚠︎ These characters can't be typed and will be skipped (\(p.skippedCount)×): \(list)")
        }
        if p.folded { info.append("Smart quotes, dashes and accented letters were converted to ASCII.") }
        if p.strippedTrailingNewline { info.append("The trailing Enter won't be sent – press Enter yourself to run the last line.") }
        info.append("Press Esc or the hotkey again to stop. Switching to another app stops typing too.")
        if offerDontAskAgain {
            info.append("“Type, Don't Ask Again” turns this dialog off for long and multi-line text. Turn it back on in the menu: “Confirm Long / Multi-line Text”.")
        }
        alert.informativeText = info.joined(separator: "\n\n")
        alert.accessoryView = previewView(p.text)
        alert.addButton(withTitle: "Type")
        alert.addButton(withTitle: "Cancel").keyEquivalent = "\u{1b}"
        if offerDontAskAgain {
            alert.addButton(withTitle: "Type, Don't Ask Again")
        }
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            return true
        case .alertThirdButtonReturn:
            settings.confirmLong = false
            return true
        default:
            return false
        }
    }

    // MARK: - About

    private func showAbout() {
        aboutWindow.show()
    }

    private func previewView(_ text: String) -> NSView {
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 460, height: 160))
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        let textView = NSTextView(frame: scroll.bounds)
        textView.isEditable = false
        textView.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        let limit = 5000
        textView.string = text.count > limit ? String(text.prefix(limit)) + "\n…" : text
        textView.autoresizingMask = [.width]
        scroll.documentView = textView
        return scroll
    }

    private func estimate(_ p: PreparedText) -> TimeInterval {
        let perChar = Double(settings.charDelayMs) / 1000 + 0.012
        let newlines = Double(p.newlineCount)
        return (Double(p.text.count) - newlines) * perChar + newlines * Double(settings.newlineDelayMs) / 1000
    }

    private func formatDuration(_ t: TimeInterval) -> String {
        let s = Int(t.rounded(.up))
        return s < 60 ? "\(s) s" : "\(s / 60) min \(s % 60) s"
    }

    private func describe(_ ch: Character) -> String {
        let scalars = ch.unicodeScalars.map { String(format: "U+%04X", $0.value) }.joined(separator: " ")
        let visible = ch.unicodeScalars.allSatisfy { !$0.properties.isWhitespace && $0.value >= 0x20 && !(0x7F...0x9F).contains($0.value) }
        return visible ? "“\(ch)”" : "[\(scalars)]"
    }

    private func showAlert(_ title: String, _ text: String, returnTo target: NSRunningApplication? = nil) {
        activateSelf()
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.runModal()
        if let target { reactivate(target) }
    }

    private func activateSelf() {
        if #available(macOS 14.0, *) {
            NSApp.activate()
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func reactivate(_ app: NSRunningApplication) {
        if #available(macOS 14.0, *) {
            NSApp.yieldActivation(to: app)
            app.activate()
        } else {
            app.activate(options: [.activateIgnoringOtherApps])
        }
    }

    private func waitUntilFront(_ app: NSRunningApplication, attempt: Int = 0, then done: @escaping (Bool) -> Void) {
        if NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier {
            // Give the browser window a moment to regain keyboard focus.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { done(true) }
        } else if attempt >= 60 {
            done(false)
        } else {
            if attempt % 10 == 9 { reactivate(app) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                self?.waitUntilFront(app, attempt: attempt + 1, then: done)
            }
        }
    }

    // MARK: - Permissions and login item

    private func ensureAccessibility() -> Bool {
        if AXIsProcessTrusted() { return true }
        activateSelf()
        let alert = NSAlert()
        alert.messageText = "Accessibility access needed"
        alert.informativeText = """
        iDracPaste needs Accessibility access to send key presses.

        System Settings → Privacy & Security → Accessibility → turn on iDracPaste.

        If iDracPaste is already enabled there and this message keeps coming back: select it, remove it with “–”, \
        add it again from /Applications and restart the app.
        """
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Restart iDracPaste")
        alert.addButton(withTitle: "Cancel")
        switch alert.runModal() {
        case .alertFirstButtonReturn: openAccessibilitySettings()
        case .alertSecondButtonReturn: relaunch()
        default: break
        }
        return false
    }

    private func relaunch() {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", Bundle.main.bundlePath]
        try? task.run()
        NSApp.terminate(nil)
    }

    private func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
                if service.status == .requiresApproval {
                    StickyMenu.whenClosed { [self] in
                        showAlert("Approval required",
                                  "Turn on iDracPaste in System Settings → General → Login Items.")
                        SMAppService.openSystemSettingsLoginItems()
                    }
                }
            }
        } catch {
            StickyMenu.whenClosed { [self] in
                showAlert("Couldn't change Launch at Login",
                          error.localizedDescription + "\n\nMake sure the app is in /Applications.")
            }
        }
    }
}
