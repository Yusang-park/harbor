import AppKit
import HarborCore

/// A text file open for editing in the pane. ⌘S saves it. Until then its edits live here, also while the pane shows something else.
@MainActor
final class FileEditor: NSView, NSTextViewDelegate {
    let url: URL
    let text = CodeTextView(usingTextLayoutManager: false)
    /// Whether the text differs from the saved one.
    private(set) var isEdited = false { didSet { if isEdited != oldValue { onEdited() } } }
    var onEdited: () -> Void = {}
    private var file: TextFile
    private let scroll = NSScrollView()
    /// Its own, so undoing here never reaches into another file or window field.
    private let undo = UndoManager()

    /// Nil when the file cannot be edited as text.
    init?(_ url: URL) {
        guard let file = TextFile(url) else { return nil }
        self.url = url
        self.file = file
        super.init(frame: .zero)
        text.setUp()
        text.delegate = self
        scroll.documentView = text
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        scroll.backgroundColor = Theme.current.background
        scroll.autoresizingMask = [.width, .height]
        addSubview(scroll)
        load()
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    /// Shows the file's own text, with the cursor and the scroll where they were.
    private func load() {
        let selection = text.selectedRange(), place = scroll.contentView.bounds.origin
        text.textStorage!.setAttributedString(NSAttributedString(string: file.text, attributes: CodeTextView.look))
        let length = text.textStorage!.length
        text.setSelectedRange(NSRange(location: min(selection.location, length), length: 0))
        scroll.contentView.scroll(to: place)
        scroll.reflectScrolledClipView(scroll.contentView)
        undo.removeAllActions()
        isEdited = false
    }

    func undoManager(for view: NSTextView) -> UndoManager? { undo }
    func textDidChange(_ notification: Notification) { isEdited = !text.textStorage!.mutableString.isEqual(to: file.text) }

    // MARK: Changes from elsewhere

    /// How often the shown file is looked at for an agent's changes, in seconds.
    private static let lookInterval = 1.0
    private var looks: Timer?

    /// What an agent writes shows here by itself, unless there are edits of one's own.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        looks?.invalidate()
        looks = window.map { _ in
            .scheduledTimer(withTimeInterval: Self.lookInterval, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.look() }
            }
        }
        look()
    }

    private func look() {
        guard !isEdited, file.reload() else { return }
        load()
    }

    // MARK: Keys

    /// The keys an editor has besides those of the Edit menu. False lets the key go on.
    func handle(_ shortcut: Shortcut) -> Bool {
        switch shortcut {
        case Shortcut(1, .command): save()
        case Shortcut(3, .command): find(.showFindInterface)
        case Shortcut(5, .command): find(.nextMatch)
        case Shortcut(5, [.command, .shift]): find(.previousMatch)
        case Shortcut(6, [.command, .shift]): undo.redo()
        case Shortcut(48, .shift) where window?.firstResponder === text: text.insertBacktab(nil)
        case Shortcut(53, []) where scroll.isFindBarVisible:
            find(.hideFindInterface)
            window?.makeFirstResponder(text)
        default: return false
        }
        return true
    }

    private func find(_ action: NSTextFinder.Action) {
        let sender = NSMenuItem()
        sender.tag = action.rawValue
        text.performTextFinderAction(sender)
    }

    // MARK: Saving

    /// Writes the edits. `then` runs once they are written, or when there are none.
    func save(then: @escaping () -> Void = {}) {
        do {
            try write()
            then()
        } catch TextFile.Failure.changedElsewhere { askAboutChange(then) } catch { tell(error) }
    }

    func write(overwrites: Bool = false) throws {
        text.finishComposing()
        guard isEdited else { return }
        try file.save(text.string, overwrites: overwrites)
        // Undo stops at the saved text on its way back.
        text.breakUndoCoalescing()
        isEdited = false
    }

    /// Drops the edits for what the file holds now.
    func discard() {
        _ = file.reload()
        load()
    }

    /// Before the file closes: edits not saved yet are asked about, and `then` runs unless the person cancels.
    func finish(then: @escaping () -> Void) {
        text.finishComposing()
        guard isEdited else { return then() }
        ask(Labels.saveQuestion(url.lastPathComponent), Labels.saveDetail, [Labels.save, Labels.doNotSave]) { [self] answer in
            if answer == 0 { save(then: then) } else {
                discard()
                then()
            }
        }
    }

    private func askAboutChange(_ then: @escaping () -> Void) {
        ask(Labels.fileChanged(url.lastPathComponent), Labels.fileChangedDetail, [Labels.overwrite, Labels.loadChanged], hasDefault: false) { [self] answer in
            guard answer == 0 else { return discard() }
            do {
                try write(overwrites: true)
                then()
            } catch { tell(error) }
        }
    }

    private func tell(_ error: Error) {
        let alert = NSAlert()
        alert.messageText = Labels.fileNotSaved(url.lastPathComponent)
        alert.informativeText = error.localizedDescription
        alert.addButton(withTitle: Labels.close).keyEquivalent = "\u{1b}"
        window.map { alert.beginSheetModal(for: $0) }
    }

    /// `then` gets the number of the chosen answer; Cancel, always the last, does nothing.
    private func ask(_ question: String, _ detail: String, _ answers: [String], hasDefault: Bool = true, then: @escaping (Int) -> Void) {
        let alert = NSAlert()
        alert.messageText = question
        alert.informativeText = detail
        for answer in answers { alert.addButton(withTitle: answer) }
        // Where either answer loses someone's work, Enter chooses neither.
        if !hasDefault { alert.buttons[0].keyEquivalent = "" }
        alert.addButton(withTitle: Labels.cancel).keyEquivalent = "\u{1b}"
        guard let window else { return }
        alert.beginSheetModal(for: window) { response in
            let answer = response.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
            if answers.indices.contains(answer) { then(answer) }
        }
    }
}
