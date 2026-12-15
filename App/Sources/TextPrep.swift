import Foundation

struct PreparedText {
    /// Text ready to type: only characters from the key map, "\n" and possibly "\t".
    let text: String
    /// Unique characters that can't be typed (they will be skipped).
    let skipped: [Character]
    let skippedCount: Int
    /// Whether anything was converted to ASCII (quotes, dashes, accents…).
    let folded: Bool
    /// Whether trailing newlines were removed.
    let strippedTrailingNewline: Bool

    var newlineCount: Int { text.reduce(0) { $1 == "\n" ? $0 + 1 : $0 } }
    var lineCount: Int { text.isEmpty ? 0 : newlineCount + 1 }
}

enum TextPrep {
    /// Characters that often come from docs / web pages and that a remote console can't type.
    static let replacements: [Character: String] = {
        var r: [Character: String] = [
            "\u{201C}": "\"", "\u{201D}": "\"", "\u{201E}": "\"", "\u{201F}": "\"",
            "\u{2033}": "\"", "\u{00AB}": "\"", "\u{00BB}": "\"",
            "\u{2018}": "'", "\u{2019}": "'", "\u{201A}": "'", "\u{201B}": "'",
            "\u{2032}": "'", "\u{2039}": "'", "\u{203A}": "'",
            "\u{2010}": "-", "\u{2011}": "-", "\u{2012}": "-", "\u{2013}": "-",
            "\u{2014}": "-", "\u{2015}": "-", "\u{2212}": "-",
            "\u{2026}": "...",
            "\u{00A0}": " ", "\u{202F}": " ", "\u{205F}": " ", "\u{3000}": " ",
            "\u{200B}": "", "\u{200C}": "", "\u{200D}": "", "\u{2060}": "", "\u{FEFF}": "",
            "\u{2022}": "*", "\u{00B7}": "*", "\u{00D7}": "x",
            "ł": "l", "Ł": "L", "đ": "d", "Đ": "D", "ø": "o", "Ø": "O",
            "ß": "ss", "æ": "ae", "Æ": "AE", "œ": "oe", "Œ": "OE",
        ]
        for scalar in 0x2000...0x200A {   // spaces of various widths
            r[Character(Unicode.Scalar(scalar)!)] = " "
        }
        return r
    }()

    static func prepare(_ raw: String, keymap: [Character: KeyStroke], settings: Settings) -> PreparedText {
        let normalized = raw
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        var out = ""
        out.reserveCapacity(normalized.count)
        var skipped: [Character] = []
        var skippedSet = Set<Character>()
        var skippedCount = 0
        var folded = false

        func skip(_ ch: Character) {
            skippedCount += 1
            if skippedSet.insert(ch).inserted { skipped.append(ch) }
        }
        func typeable(_ s: String) -> Bool { s.allSatisfy { keymap[$0] != nil } }

        for ch in normalized {
            if ch == "\n" {
                out.append(ch)
            } else if ch == "\t" {
                switch settings.tabMode {
                case .tabKey: out.append("\t")
                case .twoSpaces: out += "  "
                case .fourSpaces: out += "    "
                }
            } else if keymap[ch] != nil {
                out.append(ch)
            } else if settings.asciiFold, let rep = replacements[ch], typeable(rep) {
                out += rep
                folded = true
            } else if settings.asciiFold,
                      case let stripped = String(ch).folding(options: [.diacriticInsensitive, .widthInsensitive], locale: nil),
                      !stripped.isEmpty, typeable(stripped) {
                out += stripped
                folded = true
            } else {
                skip(ch)
            }
        }

        var stripped = false
        if settings.stripTrailingNewline {
            while out.last == "\n" {
                out.removeLast()
                stripped = true
            }
        }

        return PreparedText(text: out, skipped: skipped, skippedCount: skippedCount,
                            folded: folded, strippedTrailingNewline: stripped)
    }
}
