import AppKit
import Carbon

enum TypingOutcome {
    case finished
    case cancelled(String)
}

/// Types text as keyboard events (CGEvent) on a background thread.
/// Every character is a real key code and Shift is sent as a separate key press –
/// browser-based KVM consoles (iDRAC, iLO…) pass this through to the server correctly.
final class Typer {
    struct Config {
        let charDelay: TimeInterval
        let newlineDelay: TimeInterval
        let keymap: [Character: KeyStroke]
    }

    private let lock = NSLock()
    private var _running = false
    private var _cancelReason: String?

    var isRunning: Bool { lock.withLock { _running } }

    func cancel(_ reason: String) {
        lock.withLock {
            if _running, _cancelReason == nil { _cancelReason = reason }
        }
    }

    private var cancelReason: String? { lock.withLock { _cancelReason } }

    func start(_ text: String, config: Config,
               progress: @escaping (Int, Int) -> Void,
               completion: @escaping (TypingOutcome) -> Void) {
        lock.withLock {
            _running = true
            _cancelReason = nil
        }
        let chars = Array(text)
        let thread = Thread { [self] in
            let outcome = run(chars, config: config, progress: progress)
            lock.withLock { _running = false }
            DispatchQueue.main.async { completion(outcome) }
        }
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    /// Sleeps in short slices so cancellation is quick. Returns false if cancelled.
    private func pause(_ seconds: TimeInterval) -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while true {
            if cancelReason != nil { return false }
            let left = end.timeIntervalSinceNow
            if left <= 0 { return true }
            Thread.sleep(forTimeInterval: min(left, 0.05))
        }
    }

    private func run(_ chars: [Character], config: Config, progress: @escaping (Int, Int) -> Void) -> TypingOutcome {
        // 1. Wait until the hotkey modifiers are released – otherwise ⌘/⌥/⌃ would combine with the typed keys.
        let modifiers: CGEventFlags = [.maskCommand, .maskAlternate, .maskControl, .maskShift]
        let deadline = Date().addingTimeInterval(5)
        while !CGEventSource.flagsState(.combinedSessionState).intersection(modifiers).isEmpty {
            if let reason = cancelReason { return .cancelled(reason) }
            if Date() > deadline {
                return .cancelled("The ⌘ / ⌥ / ⌃ / ⇧ keys were still held down. Release them right after pressing the hotkey.")
            }
            Thread.sleep(forTimeInterval: 0.02)
        }
        guard pause(0.15) else { return .cancelled(cancelReason ?? "Cancelled.") }

        let source = CGEventSource(stateID: .hidSystemState)
        let gap = min(0.02, max(0.004, config.charDelay / 3))
        let total = chars.count

        for (index, ch) in chars.enumerated() {
            if let reason = cancelReason { return .cancelled(reason) }

            let stroke: KeyStroke
            switch ch {
            case "\n": stroke = KeyStroke(keyCode: KeyMap.returnKey, shift: false)
            case "\t": stroke = KeyStroke(keyCode: KeyMap.tabKey, shift: false)
            default:
                guard let s = config.keymap[ch] else { continue }   // shouldn't happen – TextPrep filters these out
                stroke = s
            }

            press(stroke, source: source, gap: gap)

            if index % 5 == 0 || index == total - 1 {
                let done = index + 1
                DispatchQueue.main.async { progress(done, total) }
            }
            guard pause(ch == "\n" ? config.newlineDelay : config.charDelay) else {
                return .cancelled(cancelReason ?? "Cancelled.")
            }
        }
        return .finished
    }

    private func press(_ k: KeyStroke, source: CGEventSource?, gap: TimeInterval) {
        func post(_ code: CGKeyCode, down: Bool, flags: CGEventFlags) {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { return }
            event.flags = flags   // explicit: no stray ⌘/⌥/⌃
            event.post(tap: .cghidEventTap)
        }
        if k.shift {
            post(KeyMap.shiftKey, down: true, flags: .maskShift)
            Thread.sleep(forTimeInterval: gap)
            post(k.keyCode, down: true, flags: .maskShift)
            Thread.sleep(forTimeInterval: gap)
            post(k.keyCode, down: false, flags: .maskShift)
            Thread.sleep(forTimeInterval: gap)
            post(KeyMap.shiftKey, down: false, flags: [])
        } else {
            post(k.keyCode, down: true, flags: [])
            Thread.sleep(forTimeInterval: gap)
            post(k.keyCode, down: false, flags: [])
        }
    }
}
