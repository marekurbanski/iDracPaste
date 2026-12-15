import AppKit

// Test mode: `IDracPaste --dry-run [--current-layout] < file.txt`
// Prints which keys would be sent. Types nothing.
if CommandLine.arguments.contains("--dry-run") {
    let raw = String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
    let settings = Settings.shared
    let mode: LayoutMode = CommandLine.arguments.contains("--current-layout") ? .current : .us
    let keymap = KeyMap.build(mode)
    let prepared = TextPrep.prepare(raw, keymap: keymap, settings: settings)
    for ch in prepared.text {
        switch ch {
        case "\n": print("⏎  Return (\(KeyMap.returnKey))")
        case "\t": print("⇥  Tab (\(KeyMap.tabKey))")
        default:
            let k = keymap[ch]!
            print("\(String(reflecting: String(ch)))  key \(k.keyCode)\(k.shift ? " + Shift" : "")")
        }
    }
    print("---")
    print("characters: \(prepared.text.count), lines: \(prepared.lineCount), ASCII conversion: \(prepared.folded), "
          + "trailing Enter removed: \(prepared.strippedTrailingNewline)")
    if !prepared.skipped.isEmpty {
        print("skipped (\(prepared.skippedCount)): " + prepared.skipped.map { String(reflecting: String($0)) }.joined(separator: " "))
    }
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
