import AppKit

enum ClipboardText {
    // Keep this policy at the clipboard boundary, separate from displayed text.
    // Iterate scalars: Character groups CRLF and emoji sequences together.
    static func sanitize(_ text: String) -> String {
        var output = String.UnicodeScalarView()
        var previousWasCR = false
        for scalar in text.unicodeScalars {
            let value = scalar.value
            let followsCR = previousWasCR
            previousWasCR = value == 0x0D
            if value == 0x0D {
                output.append("\n")
                continue
            }
            if value == 0x0A && followsCR { continue }
            switch value {
            case 0x09, 0x0A:
                output.append(scalar)
            case 0x00...0x1F, 0x7F...0x9F,
                 0x200B...0x200F, 0x2060...0x2064, 0xFEFF,
                 0x202A...0x202E, 0x2066...0x2069, 0xE0000...0xE007F:
                continue
            default:
                output.append(scalar)
            }
        }
        return String(output)
    }

    // All application-owned result copy actions must use this entry point.
    @MainActor static func copy(_ text: String, to pasteboard: NSPasteboard = .general) {
        let sanitized = sanitize(text)
        pasteboard.clearContents()
        pasteboard.setString(sanitized, forType: .string)
    }
}
