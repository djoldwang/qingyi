import AppKit

extension QingyiTests {
    @MainActor static func clipboardTextTests() {
        let removed: [ClosedRange<UInt32>] = [
            0x00...0x08, 0x0B...0x0C, 0x0E...0x1F, 0x7F...0x7F, 0x80...0x9F,
            0x200B...0x200F, 0x2060...0x2064, 0xFEFF...0xFEFF,
            0x202A...0x202E, 0x2066...0x2069, 0xE0000...0xE007F
        ]
        for range in removed {
            for (edge, value) in [("first", range.lowerBound), ("last", range.upperBound)] {
                check("Clipboard removes \(edge) U+\(String(value, radix: 16).uppercased())") {
                    let input = "前" + String(Unicode.Scalar(value)!) + "after"
                    try expect(ClipboardText.sanitize(input) == "前after")
                }
            }
        }
        check("Clipboard removes every scalar in each prohibited interval") {
            for range in removed {
                for value in range {
                    try expect(ClipboardText.sanitize(String(Unicode.Scalar(value)!)).isEmpty,
                               "Retained U+\(String(value, radix: 16))")
                }
            }
        }
        check("Clipboard preserves LF and tab including leading and trailing whitespace") {
            let text = " \n\t中文 English\t\n "
            try expect(ClipboardText.sanitize(text) == text)
        }
        check("Clipboard normalizes CRLF and lone CR without doubling line breaks") {
            for (input, expected) in [("\r\n", "\n"), ("\r", "\n"),
                                      ("a\r\nb\rc\nd", "a\nb\nc\nd"),
                                      ("\r\r\n\n\r", "\n\n\n\n"),
                                      ("\r\u{200B}\n", "\n\n")] {
                try expect(ClipboardText.sanitize(input) == expected)
            }
        }
        check("Clipboard preserves ordinary Chinese English numbers punctuation and emoji scalars") {
            let text = "中文 English 123，。!? 😀👍🏽❤️🇨🇳 e\u{301}"
            try expect(Array(ClipboardText.sanitize(text).unicodeScalars) == Array(text.unicodeScalars))
            for value: UInt32 in [0x20, 0x7E, 0xA0, 0x200A, 0x2010, 0x2029,
                                  0x202F, 0x205F, 0x2065, 0x206A, 0xFEFE, 0xFF00,
                                  0xDFFFF, 0xE0080] {
                let scalar = String(Unicode.Scalar(value)!)
                try expect(ClipboardText.sanitize(scalar).unicodeScalars.elementsEqual(scalar.unicodeScalars))
            }
        }
        check("Clipboard strictly removes emoji joiners and flag tags as required") {
            try expect(ClipboardText.sanitize("👨‍👩‍👧‍👦") == "👨👩👧👦")
            let taggedFlag = "🏴\u{E0067}\u{E0062}\u{E0065}\u{E006E}\u{E0067}\u{E007F}"
            try expect(ClipboardText.sanitize(taggedFlag) == "🏴")
        }
        check("Clipboard filtering handles empty and fully removed text and is idempotent") {
            try expect(ClipboardText.sanitize("").isEmpty)
            try expect(ClipboardText.sanitize("\0\u{200D}\u{2069}\u{E007F}").isEmpty)
            let mixed = "\r\nA\u{202E}中文\u{FEFF}👨‍👩\r\t"
            let once = ClipboardText.sanitize(mixed)
            try expect(ClipboardText.sanitize(once) == once)
        }
        check("Single-result clipboard entry filters text and replaces previous pasteboard contents") {
            let board = NSPasteboard.withUniqueName()
            defer { board.releaseGlobally() }
            board.setString("<b>old</b>", forType: .html)
            ClipboardText.copy("AI\r\n结果\u{202E}\u{200B}\u{1B}[31m", to: board)
            try expect(board.string(forType: .string) == "AI\n结果[31m")
            try expect(board.string(forType: .html) == nil)
            ClipboardText.copy("\u{200B}", to: board)
            try expect(board.string(forType: .string) == "")
        }
        check("Service result clipboard entry applies the same policy for every service") {
            let board = NSPasteboard.withUniqueName()
            defer { board.releaseGlobally() }
            for id: TranslationServiceID in [.youdao, .google, .ai] {
                let service = ServiceTranslationResult(id: id,
                    result: BuiltinTranslationResult(text: "前\r\n后\u{2066}\u{200D}\u{E007F}"))
                service.copy(to: board)
                try expect(board.string(forType: .string) == "前\n后")
            }
        }
    }
}
