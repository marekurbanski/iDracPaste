import Carbon
import Foundation

enum TabMode: String, CaseIterable {
    case tabKey, twoSpaces, fourSpaces

    var title: String {
        switch self {
        case .tabKey: return "Tab key"
        case .twoSpaces: return "2 spaces"
        case .fourSpaces: return "4 spaces"
        }
    }
}

enum LayoutMode: String, CaseIterable {
    case us, current

    var title: String {
        switch self {
        case .us: return "US key positions (recommended: iDRAC, iLO, IPMI)"
        case .current: return "Current Mac keyboard layout"
        }
    }
}

struct HotKeyPreset {
    let id: String
    let title: String
    let keyCode: UInt32
    let modifiers: UInt32

    static let all: [HotKeyPreset] = [
        HotKeyPreset(id: "ctrlOptCmdV", title: "⌃⌥⌘V", keyCode: UInt32(kVK_ANSI_V),
                     modifiers: UInt32(controlKey | optionKey | cmdKey)),
        HotKeyPreset(id: "ctrlShiftCmdV", title: "⌃⇧⌘V", keyCode: UInt32(kVK_ANSI_V),
                     modifiers: UInt32(controlKey | shiftKey | cmdKey)),
        HotKeyPreset(id: "ctrlOptV", title: "⌃⌥V", keyCode: UInt32(kVK_ANSI_V),
                     modifiers: UInt32(controlKey | optionKey)),
        HotKeyPreset(id: "F13", title: "F13", keyCode: UInt32(kVK_F13), modifiers: 0),
    ]

    static func find(_ id: String) -> HotKeyPreset {
        all.first { $0.id == id } ?? all[0]
    }
}

final class Settings {
    static let shared = Settings()
    private let d = UserDefaults.standard

    static let charDelayOptions = [20, 30, 50, 80, 120, 200]
    static let newlineDelayOptions = [200, 500, 1000, 2000, 3000]

    private init() {
        d.register(defaults: [
            "charDelayMs": 50,
            "newlineDelayMs": 500,
            "tabMode": TabMode.twoSpaces.rawValue,
            "layoutMode": LayoutMode.us.rawValue,
            "asciiFold": true,
            "stripTrailingNewline": true,
            "confirmLong": true,
            "hotKey": HotKeyPreset.all[0].id,
        ])
    }

    var charDelayMs: Int {
        get { d.integer(forKey: "charDelayMs") }
        set { d.set(newValue, forKey: "charDelayMs") }
    }
    var newlineDelayMs: Int {
        get { d.integer(forKey: "newlineDelayMs") }
        set { d.set(newValue, forKey: "newlineDelayMs") }
    }
    var tabMode: TabMode {
        get { TabMode(rawValue: d.string(forKey: "tabMode") ?? "") ?? .twoSpaces }
        set { d.set(newValue.rawValue, forKey: "tabMode") }
    }
    var layoutMode: LayoutMode {
        get { LayoutMode(rawValue: d.string(forKey: "layoutMode") ?? "") ?? .us }
        set { d.set(newValue.rawValue, forKey: "layoutMode") }
    }
    /// Convert smart punctuation and accented letters to plain ASCII.
    var asciiFold: Bool {
        get { d.bool(forKey: "asciiFold") }
        set { d.set(newValue, forKey: "asciiFold") }
    }
    /// Don't send the trailing Enter (the last command won't run by itself).
    var stripTrailingNewline: Bool {
        get { d.bool(forKey: "stripTrailingNewline") }
        set { d.set(newValue, forKey: "stripTrailingNewline") }
    }
    /// Ask before typing multi-line or long text.
    var confirmLong: Bool {
        get { d.bool(forKey: "confirmLong") }
        set { d.set(newValue, forKey: "confirmLong") }
    }
    var hotKey: HotKeyPreset {
        get { HotKeyPreset.find(d.string(forKey: "hotKey") ?? "") }
        set { d.set(newValue.id, forKey: "hotKey") }
    }
}
