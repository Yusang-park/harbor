import AppKit
import HarborCore

/// Plain text as it is typed: nothing is corrected, quotes stay straight, and lines indent as the file already does.
final class CodeTextView: NSTextView {
    private static let size: CGFloat = 13
    private static let lineHeight: CGFloat = 19
    /// How many letters wide a tab is drawn.
    private static let tabWidth: CGFloat = 4

    /// How the text looks everywhere in the file.
    static let look: [NSAttributedString.Key: Any] = {
        let font = NSFont(name: Theme.fontName, size: size)!
        let paragraph = NSMutableParagraphStyle()
        paragraph.minimumLineHeight = lineHeight
        paragraph.tabStops = []
        paragraph.defaultTabInterval = tabWidth * font.maximumAdvancement.width
        return [.font: font, .foregroundColor: Theme.current.text, .paragraphStyle: paragraph]
    }()

    func setUp() {
        isRichText = false
        allowsUndo = true
        usesFindBar = true
        isIncrementalSearchingEnabled = true
        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false
        isAutomaticTextReplacementEnabled = false
        isAutomaticSpellingCorrectionEnabled = false
        isAutomaticLinkDetectionEnabled = false
        isAutomaticDataDetectionEnabled = false
        isAutomaticTextCompletionEnabled = false
        isContinuousSpellCheckingEnabled = false
        isGrammarCheckingEnabled = false
        smartInsertDeleteEnabled = false
        inlinePredictionType = .no
        backgroundColor = Theme.current.background
        insertionPointColor = Theme.current.accent
        selectedTextAttributes = [.backgroundColor: Theme.current.raised]
        textContainerInset = NSSize(width: 11, height: 12)
        typingAttributes = Self.look
        isVerticallyResizable = true
        autoresizingMask = .width
        maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        // A long file is laid out as far as it is seen.
        layoutManager!.allowsNonContiguousLayout = true
    }

    /// Ends the syllable being composed, so it counts as typed.
    func finishComposing() {
        guard hasMarkedText() else { return }
        unmarkText()
        inputContext?.discardMarkedText()
    }

    // MARK: Indentation

    private var unit: String { Indentation.unit(in: string) }

    /// Tab indents: at the cursor, or every selected line.
    override func insertTab(_ sender: Any?) {
        let selection = selectedRange()
        guard (string as NSString).substring(with: selection).contains("\n") else { return insertText(unit, replacementRange: selection) }
        changeLines { Indentation.indent($0, by: unit) }
    }

    override func insertBacktab(_ sender: Any?) { changeLines { Indentation.outdent($0, by: unit) } }

    override func insertNewline(_ sender: Any?) {
        let selection = selectedRange(), text = string as NSString
        let line = text.lineRange(for: NSRange(location: selection.location, length: 0))
        let before = text.substring(with: NSRange(location: line.location, length: selection.location - line.location))
        insertText("\n" + Indentation.start(of: before), replacementRange: selection)
    }

    /// Changes the selected lines as one step to undo. One line keeps the cursor at its letter; several stay selected.
    private func changeLines(_ change: (String) -> String) {
        let selection = selectedRange(), text = string as NSString
        let lines = text.lineRange(for: selection), old = text.substring(with: lines), new = change(old)
        guard new != old else { return }
        insertText(new, replacementRange: lines)
        let grown = (new as NSString).length - lines.length
        setSelectedRange(old.dropLast().contains("\n") ? NSRange(location: lines.location, length: lines.length + grown)
                                                       : NSRange(location: max(selection.location + grown, lines.location), length: 0))
    }
}
