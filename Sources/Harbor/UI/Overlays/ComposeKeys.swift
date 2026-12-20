import AppKit

/// Keys shared by the windows where a message is written: Enter sends, Shift+Enter adds a line,
/// Control+V (or Command+V holding an image) attaches images.
@MainActor
enum ComposeKeys {
    enum Outcome { case submit, handled, pass }

    static func handle(_ event: NSEvent, attachments: Attachments) -> Outcome {
        let editor = NSApp.keyWindow?.firstResponder as? NSTextView
        // Enter while Korean is being composed finishes the syllable.
        if editor?.hasMarkedText() == true { return .pass }
        switch Shortcut(event) {
        case Shortcut(36, []): return .submit
        case Shortcut(36, .shift):
            editor?.insertNewlineIgnoringFieldEditor(nil)
            return .handled
        case Shortcut(9, .control): return attachments.paste() ? .handled : .pass
        case Shortcut(9, .command) where Clipboard.holdsOnlyImage: return attachments.paste() ? .handled : .pass
        default: return .pass
        }
    }
}
