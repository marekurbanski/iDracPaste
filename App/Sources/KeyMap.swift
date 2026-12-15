import Carbon

struct KeyStroke: Equatable {
    let keyCode: CGKeyCode
    let shift: Bool
}

/// Character → physical key (+ Shift) map.
/// Remote consoles (iDRAC, iLO, IPMI KVM) forward key codes to the server, not characters,
/// so only plain keys with an optional Shift are sent – never Option.
enum KeyMap {
    static let returnKey: CGKeyCode = CGKeyCode(kVK_Return)
    static let tabKey: CGKeyCode = CGKeyCode(kVK_Tab)
    static let shiftKey: CGKeyCode = CGKeyCode(kVK_Shift)

    static func build(_ mode: LayoutMode) -> [Character: KeyStroke] {
        switch mode {
        case .us: return usANSI
        case .current: return currentLayout() ?? usANSI
        }
    }

    /// US ANSI layout – what the server behind the console usually expects.
    static let usANSI: [Character: KeyStroke] = {
        var m: [Character: KeyStroke] = [:]
        let plain: [(String, Int)] = [
            ("a", kVK_ANSI_A), ("b", kVK_ANSI_B), ("c", kVK_ANSI_C), ("d", kVK_ANSI_D),
            ("e", kVK_ANSI_E), ("f", kVK_ANSI_F), ("g", kVK_ANSI_G), ("h", kVK_ANSI_H),
            ("i", kVK_ANSI_I), ("j", kVK_ANSI_J), ("k", kVK_ANSI_K), ("l", kVK_ANSI_L),
            ("m", kVK_ANSI_M), ("n", kVK_ANSI_N), ("o", kVK_ANSI_O), ("p", kVK_ANSI_P),
            ("q", kVK_ANSI_Q), ("r", kVK_ANSI_R), ("s", kVK_ANSI_S), ("t", kVK_ANSI_T),
            ("u", kVK_ANSI_U), ("v", kVK_ANSI_V), ("w", kVK_ANSI_W), ("x", kVK_ANSI_X),
            ("y", kVK_ANSI_Y), ("z", kVK_ANSI_Z),
            ("1", kVK_ANSI_1), ("2", kVK_ANSI_2), ("3", kVK_ANSI_3), ("4", kVK_ANSI_4),
            ("5", kVK_ANSI_5), ("6", kVK_ANSI_6), ("7", kVK_ANSI_7), ("8", kVK_ANSI_8),
            ("9", kVK_ANSI_9), ("0", kVK_ANSI_0),
            ("-", kVK_ANSI_Minus), ("=", kVK_ANSI_Equal), ("[", kVK_ANSI_LeftBracket),
            ("]", kVK_ANSI_RightBracket), ("\\", kVK_ANSI_Backslash), (";", kVK_ANSI_Semicolon),
            ("'", kVK_ANSI_Quote), (",", kVK_ANSI_Comma), (".", kVK_ANSI_Period),
            ("/", kVK_ANSI_Slash), ("`", kVK_ANSI_Grave), (" ", kVK_Space),
        ]
        let shifted: [(String, Int)] = [
            ("!", kVK_ANSI_1), ("@", kVK_ANSI_2), ("#", kVK_ANSI_3), ("$", kVK_ANSI_4),
            ("%", kVK_ANSI_5), ("^", kVK_ANSI_6), ("&", kVK_ANSI_7), ("*", kVK_ANSI_8),
            ("(", kVK_ANSI_9), (")", kVK_ANSI_0), ("_", kVK_ANSI_Minus), ("+", kVK_ANSI_Equal),
            ("{", kVK_ANSI_LeftBracket), ("}", kVK_ANSI_RightBracket), ("|", kVK_ANSI_Backslash),
            (":", kVK_ANSI_Semicolon), ("\"", kVK_ANSI_Quote), ("<", kVK_ANSI_Comma),
            (">", kVK_ANSI_Period), ("?", kVK_ANSI_Slash), ("~", kVK_ANSI_Grave),
        ]
        for (s, code) in plain {
            m[Character(s)] = KeyStroke(keyCode: CGKeyCode(code), shift: false)
            if let up = s.uppercased().first, up != Character(s) {
                m[up] = KeyStroke(keyCode: CGKeyCode(code), shift: true)
            }
        }
        for (s, code) in shifted {
            m[Character(s)] = KeyStroke(keyCode: CGKeyCode(code), shift: true)
        }
        return m
    }()

    /// Reverse map built from the current Mac keyboard layout (UCKeyTranslate).
    /// Call on the main thread (required by TIS).
    static func currentLayout() -> [Character: KeyStroke]? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
        let kbdType = UInt32(LMGetKbdType())
        var map: [Character: KeyStroke] = [:]

        data.withUnsafeBytes { (buf: UnsafeRawBufferPointer) in
            guard let layout = buf.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return }
            for shift in [false, true] {
                let modState: UInt32 = shift ? UInt32((Carbon.shiftKey >> 8) & 0xFF) : 0
                // Codes < 65 are the main keys; the numeric keypad comes later, so it has lower priority.
                for code in 0..<128 {
                    var deadKeys: UInt32 = 0
                    var length = 0
                    var chars = [UniChar](repeating: 0, count: 4)
                    let status = UCKeyTranslate(layout, UInt16(code), UInt16(kUCKeyActionDown), modState,
                                                kbdType, OptionBits(kUCKeyTranslateNoDeadKeysMask),
                                                &deadKeys, chars.count, &length, &chars)
                    guard status == noErr, length == 1,
                          chars[0] >= 0x20, chars[0] < 0x7F,
                          let scalar = Unicode.Scalar(chars[0]) else { continue }
                    let ch = Character(scalar)
                    if map[ch] == nil {
                        map[ch] = KeyStroke(keyCode: CGKeyCode(code), shift: shift)
                    }
                }
            }
        }
        return map.isEmpty ? nil : map
    }
}
