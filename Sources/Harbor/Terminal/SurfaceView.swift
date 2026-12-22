// Keyboard and IME handling adapted from Ghostty (MIT License, Copyright (c) 2024 Mitchell Hashimoto, Ghostty contributors).
import AppKit
import HarborCore
import GhosttyKit

/// One Ghostty terminal.
final class SurfaceView: NSView {
    let sessionID: String
    var onClose: (Bool) -> Void = { _ in }
    var onFocus: () -> Void = {}
    /// A plain click landed on this word. It may be a file path.
    var onWordClick: (String) -> Void = { _ in }
    /// Whether a word names a file, so it is underlined under the pointer.
    var namesFile: (String) -> Bool = { _ in false }
    /// The web page a word names, which the wheel button opens in the browser.
    var webPage: (String) -> URL? = { _ in nil }
    /// The path a click copies, for a path that opens no file: one the agent cut short with "…",
    /// read whole from its record, or one whose file is gone.
    var pathToCopy: (String) -> String? = { _ in nil }
    var onCopied: (String) -> Void = { _ in }
    /// The address of a link the program marked, while the pointer is on it.
    var markedLink: String? { didSet { if markedLink != oldValue, markedLink != nil { NSCursor.pointingHand.set() } } }
    /// The file name under the pointer, in this view's coordinates, or nil when there is none.
    var onLinkHover: ([NSRect]) -> Void = { _ in }
    /// The last word under the pointer and whether it names a file, so a file is looked up once per word.
    private var hoveredWord: (text: String, isFile: Bool)?
    private(set) var surface: ghostty_surface_t?
    private var markedText = ""
    /// Non-nil while a key-down event is being interpreted by the input method.
    private var pendingText: [String]?
    private var lastKeyEquivalent: TimeInterval?
    private var cellSize = NSSize.zero
    private var leftButton = LeftButton.up
    private var hasNewSelection = false
    private var bringsHarborForward = false

    init(sessionID: String, frame: NSRect) {
        self.sessionID = sessionID
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL, .string])
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    static func from(_ userdata: UnsafeMutableRawPointer?) -> SurfaceView {
        Unmanaged<SurfaceView>.fromOpaque(userdata!).takeUnretainedValue()
    }

    func create(app: ghostty_app_t, command: String, folder: String) {
        var config = ghostty_surface_config_new()
        config.platform_tag = GHOSTTY_PLATFORM_MACOS
        config.platform.macos.nsview = Unmanaged.passUnretained(self).toOpaque()
        config.userdata = Unmanaged.passUnretained(self).toOpaque()
        config.scale_factor = Double(window!.backingScaleFactor)
        surface = command.withCString { commandPointer in
            folder.withCString { folderPointer in
                config.command = commandPointer
                config.working_directory = folderPointer
                return ghostty_surface_new(app, &config)
            }
        }
        viewDidChangeBackingProperties()
        updateDisplay()
        NotificationCenter.default.addObserver(self, selector: #selector(updateDisplay), name: NSWindow.didChangeScreenNotification, object: window)
        NotificationCenter.default.addObserver(self, selector: #selector(updateOcclusion), name: NSWindow.didChangeOcclusionStateNotification, object: window)
    }

    func destroy() {
        NotificationCenter.default.removeObserver(self)
        guard let surface else { return }
        self.surface = nil
        ghostty_surface_free(surface)
    }

    /// Keeps the picture on screen for a moment while the terminal changes size, so the clearing and redrawing
    /// that tmux and the agent do on a resize is not seen.
    func holdPicture(for seconds: TimeInterval) {
        guard let layer, let contents = layer.contents else { return }
        let still = CALayer()
        still.contents = contents
        still.contentsGravity = .topLeft
        still.contentsScale = layer.contentsScale
        still.backgroundColor = Theme.current.background.cgColor
        still.frame = layer.bounds
        still.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.addSublayer(still)
        CATransaction.commit()
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            still.removeFromSuperlayer()
            CATransaction.commit()
        }
    }

    func setVisible(_ visible: Bool) {
        guard let surface else { return }
        ghostty_surface_set_occlusion(surface, visible)
    }

    func setCellSize(width: UInt32, height: UInt32) {
        cellSize = convertFromBacking(NSSize(width: Double(width), height: Double(height)))
    }

    @objc private func updateOcclusion() {
        guard let window, !isHidden else { return }
        setVisible(window.occlusionState.contains(.visible))
    }

    @objc private func updateDisplay() {
        guard let surface, let number = window?.screen?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32 else { return }
        ghostty_surface_set_display_id(surface, number)
    }

    // MARK: Geometry and focus

    override var acceptsFirstResponder: Bool { true }
    /// The click that brings Harbor to the front also chooses the session under it.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        updateSize()
    }

    private func updateSize() {
        guard let surface, bounds.width > 0, bounds.height > 0 else { return }
        let pixels = convertToBacking(bounds.size)
        ghostty_surface_set_size(surface, UInt32(pixels.width), UInt32(pixels.height))
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        guard let window, let surface else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer?.contentsScale = window.backingScaleFactor
        CATransaction.commit()
        ghostty_surface_set_content_scale(surface, window.backingScaleFactor, window.backingScaleFactor)
        updateSize()
    }

    override func becomeFirstResponder() -> Bool { setFocus(true); onFocus(); return true }
    override func resignFirstResponder() -> Bool { setFocus(false); return true }

    private func setFocus(_ focused: Bool) {
        guard let surface else { return }
        ghostty_surface_set_focus(surface, focused)
    }

    // MARK: Keyboard

    override func keyDown(with event: NSEvent) {
        onLinkHover([])
        guard let surface else { return }
        let wanted = GhosttyInput.flags(ghostty_surface_key_translation_mods(surface, GhosttyInput.mods(event.modifierFlags)))
        var translationMods = event.modifierFlags
        for flag in [NSEvent.ModifierFlags.shift, .control, .option, .command] {
            if wanted.contains(flag) { translationMods.insert(flag) } else { translationMods.remove(flag) }
        }
        // The original event must be reused when nothing changed, or Korean input breaks.
        let translated = translationMods == event.modifierFlags ? event : event.copy(with: translationMods)
        let action = event.isARepeat ? GHOSTTY_ACTION_REPEAT : GHOSTTY_ACTION_PRESS

        pendingText = []
        defer { pendingText = nil }
        let hadMarkedText = !markedText.isEmpty
        let layoutBefore = GhosttyInput.keyboardLayoutID
        lastKeyEquivalent = nil
        interpretKeyEvents([translated])
        if !hadMarkedText, layoutBefore != GhosttyInput.keyboardLayoutID { return }
        syncPreedit(clear: hadMarkedText)

        let composing = !markedText.isEmpty || hadMarkedText
        let committed = pendingText!.filter { !(composing && GhosttyInput.isControlCharacter($0)) }
        if hadMarkedText, !pendingText!.isEmpty {
            committed.forEach { sendCommitted($0, action: action) }
            if replaysAfterCommit(translated) { send(event, action: action, mods: translationMods) }
        } else if !pendingText!.isEmpty {
            committed.forEach { send(event, action: action, mods: translationMods, text: $0) }
        } else if !(composing && GhosttyInput.isControlCharacter(event.characters)) {
            send(event, action: action, mods: translationMods, text: translated.ghosttyText, composing: composing)
        }
    }

    override func keyUp(with event: NSEvent) {
        send(event, action: GHOSTTY_ACTION_RELEASE, mods: event.modifierFlags)
    }

    override func flagsChanged(with event: NSEvent) {
        guard markedText.isEmpty else { return }
        let modifier: ghostty_input_mods_e
        switch event.keyCode {
        case 0x39: modifier = GHOSTTY_MODS_CAPS
        case 0x38, 0x3C: modifier = GHOSTTY_MODS_SHIFT
        case 0x3B, 0x3E: modifier = GHOSTTY_MODS_CTRL
        case 0x3A, 0x3D: modifier = GHOSTTY_MODS_ALT
        case 0x37, 0x36: modifier = GHOSTTY_MODS_SUPER
        default: return
        }
        let isDown = GhosttyInput.mods(event.modifierFlags).rawValue & modifier.rawValue != 0
        send(event, action: isDown ? GHOSTTY_ACTION_PRESS : GHOSTTY_ACTION_RELEASE, mods: event.modifierFlags)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.type == .keyDown, window?.firstResponder === self, let surface else { return false }
        var key = event.ghosttyKey(GHOSTTY_ACTION_PRESS, translationMods: event.modifierFlags)
        var flags = ghostty_binding_flags_e(0)
        let isBinding = (event.characters ?? "").withCString { text in
            key.text = text
            return ghostty_surface_key_is_binding(surface, key, &flags)
        }
        // ⌃V, the agents' own key for an image, takes the same way as ⌘V.
        if event.keyCode == 9, event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .control, pasteImage() { return true }
        if isBinding {
            let isPaste = event.keyCode == 9 && event.modifierFlags.contains(.command)
            if !(isPaste && pasteImage()) { keyDown(with: event) }
            return true
        }

        if event.charactersIgnoringModifiers == "\r" {
            guard event.modifierFlags.contains(.control) else { return false }
            keyDown(with: event)
            return true
        }
        guard event.timestamp != 0, !event.modifierFlags.isDisjoint(with: [.command, .control]) else {
            lastKeyEquivalent = nil
            return false
        }
        // A second pass with the same timestamp means nothing else handled the key.
        if lastKeyEquivalent == event.timestamp {
            lastKeyEquivalent = nil
            keyDown(with: event)
            return true
        }
        lastKeyEquivalent = event.timestamp
        return false
    }

    override func doCommand(by selector: Selector) {
        if let lastKeyEquivalent, let current = NSApp.currentEvent, lastKeyEquivalent == current.timestamp {
            NSApp.sendEvent(current)
        }
    }

    private func send(_ event: NSEvent, action: ghostty_input_action_e, mods: NSEvent.ModifierFlags, text: String? = nil, composing: Bool = false) {
        guard let surface else { return }
        var key = event.ghosttyKey(action, translationMods: mods)
        key.composing = composing
        guard let text, !text.isEmpty, !GhosttyInput.isControlCharacter(text) else { _ = ghostty_surface_key(surface, key); return }
        text.withCString { key.text = $0; _ = ghostty_surface_key(surface, key) }
    }

    private func sendCommitted(_ text: String, action: ghostty_input_action_e) {
        guard let surface else { return }
        var key = ghostty_input_key_s()
        key.action = action
        text.withCString { key.text = $0; _ = ghostty_surface_key(surface, key) }
    }

    private func replaysAfterCommit(_ event: NSEvent) -> Bool {
        switch event.keyCode {
        case 124, 125, 126: return true
        // The Korean input method already leaves the caret in place for a plain left arrow.
        case 123: return !event.modifierFlags.isDisjoint(with: [.shift, .control, .option, .command])
        default: return false
        }
    }

    private func syncPreedit(clear: Bool) {
        guard let surface else { return }
        if !markedText.isEmpty {
            markedText.withCString { ghostty_surface_preedit(surface, $0, UInt(markedText.utf8.count)) }
        } else if clear {
            ghostty_surface_preedit(surface, nil, 0)
        }
    }

    @objc func copy(_ sender: Any?) { perform(binding: "copy_to_clipboard") }
    @objc func paste(_ sender: Any?) { if !pasteImage() { perform(binding: "paste_from_clipboard") } }

    /// Claude Code reads images from the clipboard itself when it receives Control+V.
    /// An image on the clipboard goes in as the path of a file Harbor saves it to. Claude Code and Codex take a pasted
    /// image path as an attachment at once; asking them to read the clipboard themselves often failed on the first try.
    private func pasteImage() -> Bool {
        guard let surface, Clipboard.holdsOnlyImage, let url = Attachments.saveClipboardImage() else { return false }
        let text = url.path.replacingOccurrences(of: " ", with: "\\ ")
        text.withCString { ghostty_surface_paste_text(surface, $0, UInt(text.utf8.count)) }
        return true
    }

    private func perform(binding: String) {
        guard let surface else { return }
        _ = binding.withCString { ghostty_surface_binding_action(surface, $0, UInt(binding.utf8.count)) }
    }

    // MARK: Mouse

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .inVisibleRect, .activeInKeyWindow], owner: self))
    }

    // Programs in the terminal receive plain clicks and drags. A drag selects in tmux, which keeps the
    // earlier lines: past the top or bottom edge it scrolls, and letting go copies the text. Double-clicking
    // selects a word in Ghostty itself.

    private enum LeftButton { case up, pressed(NSEvent), selecting, dragging }

    /// The text tmux copied when a drag ended, for translation.
    var readDragSelection: () -> String? = { nil }
    private var hasDragSelection = false

    override func mouseDown(with event: NSEvent) {
        bringsHarborForward = window?.isKeyWindow == false
        window?.makeFirstResponder(self)
        guard event.clickCount > 1 else { return leftButton = .pressed(event) }
        clearSelection()
        for _ in 1..<event.clickCount {
            button(event, GHOSTTY_MOUSE_PRESS, GHOSTTY_MOUSE_LEFT, adding: .shift)
            button(event, GHOSTTY_MOUSE_RELEASE, GHOSTTY_MOUSE_LEFT, adding: .shift)
        }
        startSelecting(at: event)
    }

    override func mouseDragged(with event: NSEvent) {
        switch leftButton {
        case .up: position(event)
        case .selecting: position(event, adding: .shift)
        case .dragging: position(event)
        case .pressed(let start):
            let from = start.locationInWindow, to = event.locationInWindow
            guard hypot(to.x - from.x, to.y - from.y) > 3 else { return }
            clearSelection()
            leftButton = .dragging
            button(start, GHOSTTY_MOUSE_PRESS, GHOSTTY_MOUSE_LEFT)
            position(event)
        }
    }

    override func mouseUp(with event: NSEvent) {
        switch leftButton {
        case .up: return
        case .selecting: button(event, GHOSTTY_MOUSE_RELEASE, GHOSTTY_MOUSE_LEFT, adding: .shift)
        case .dragging:
            button(event, GHOSTTY_MOUSE_RELEASE, GHOSTTY_MOUSE_LEFT)
            hasDragSelection = true
            hasNewSelection = false
        case .pressed where bringsHarborForward: break
        case .pressed(let start):
            clearSelection()
            // A marked web link opens beside the session, whatever text it shows.
            if let marked = markedAddress(under: event), WebLink.url(marked) != nil {
                leftButton = .up
                return onWordClick(marked)
            }
            // A click on a file opens it in Harbor and stops here: passed on, Claude Code would open its own viewer too.
            if let link = linkUnderMouse(), namesFile(link.text) {
                leftButton = .up
                return onWordClick(link.text)
            }
            // A path cut short on screen is copied whole: it cannot be read or selected from the screen.
            if let link = linkUnderMouse(), let full = pathToCopy(link.text) {
                leftButton = .up
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(full, forType: .string)
                return onCopied(full)
            }
            // Links open only when the click does not go to the program.
            let extra: NSEvent.ModifierFlags = event.modifierFlags.contains(.command) ? .shift : []
            button(start, GHOSTTY_MOUSE_PRESS, GHOSTTY_MOUSE_LEFT, adding: extra)
            button(event, GHOSTTY_MOUSE_RELEASE, GHOSTTY_MOUSE_LEFT, adding: extra)
            if let link = linkUnderMouse() { onWordClick(link.text) }
        }
        leftButton = .up
    }

    /// The path at the last mouse position, read whole from its line, and where it sits in the view.
    /// Ghostty's own word stops at "/" and "-", so it only says where to look.
    /// The file path under the pointer and the spans to underline. A long path the agent broke over several lines,
    /// carrying on at the indent of the next, is read whole.
    private func linkUnderMouse() -> (text: String, rects: [NSRect])? {
        guard let surface, cellSize.width > 0, cellSize.height > 0 else { return nil }
        var text = ghostty_text_s()
        guard ghostty_surface_quicklook_word(surface, &text) else { return nil }
        let word = String(decoding: UnsafeRawBufferPointer(start: text.text, count: Int(text.text_len)), as: UTF8.self)
        // tl_px_y is the word's baseline, padding included; the offset counts cells from the top left, row by row.
        let left = text.tl_px_x, baseline = text.tl_px_y, offset = Int(text.offset_start)
        ghostty_surface_free_text(surface, &text)
        let size = ghostty_surface_size(surface)
        let columns = Int(size.columns), rows = Int(size.rows)
        guard !word.isEmpty, columns > 0 else { return nil }
        let row = offset / columns, column = offset % columns
        let padding = left - CGFloat(column) * cellSize.width
        guard let line = readRow(row, columns: columns), let token = PathToken.around(word, near: column, in: line) else { return nil }
        var pieces = [LinkPiece(row: row, text: token.text, column: token.column)]
        var hovered = 0
        // Up to three lines on either side, while each piece runs to the right edge and the next starts at an indent.
        while hovered < 3, pieces[0].row > 0, PathToken.isIndent(of: readRow(pieces[0].row, columns: columns) ?? "", before: pieces[0].column),
              let above = readRow(pieces[0].row - 1, columns: columns), let last = PathToken.last(in: above) {
            let piece = LinkPiece(row: pieces[0].row - 1, text: last.text, column: last.column)
            guard piece.reachesEnd(of: columns) else { break }
            pieces.insert(piece, at: 0)
            hovered += 1
        }
        while pieces.count - hovered < 4, let bottom = pieces.last, bottom.row + 1 < rows, bottom.reachesEnd(of: columns),
              let below = readRow(bottom.row + 1, columns: columns), let first = PathToken.first(in: below) {
            pieces.append(LinkPiece(row: bottom.row + 1, text: first.text, column: first.column))
        }
        // The longest run of lines through the hovered one that names a file: the next line may be ordinary text.
        var used = pieces[hovered...hovered]
        if pieces.count > 1 {
            search: for length in stride(from: pieces.count, to: 1, by: -1) {
                for start in max(0, hovered - length + 1)...hovered where start + length <= pieces.count {
                    let range = pieces[start..<start + length]
                    if namesFile(range.map(\.text).joined()) { used = range; break search }
                }
            }
        }
        // Two points tall from each baseline down: the underline is drawn along its bottom edge.
        let rects = used.map { piece -> NSRect in
            NSRect(x: padding + CGFloat(piece.column) * cellSize.width, y: bounds.height - baseline - CGFloat(piece.row - row) * cellSize.height - 2,
                   width: CGFloat(PathToken.columns(piece.text)) * cellSize.width, height: 2)
        }
        return (used.map(\.text).joined(), Array(rects))
    }

    private struct LinkPiece {
        let row: Int, text: String, column: Int
        func reachesEnd(of columns: Int) -> Bool { column + PathToken.columns(text) >= columns - 1 }
    }

    private func readRow(_ row: Int, columns: Int) -> String? {
        guard let surface else { return nil }
        let line = ghostty_selection_s(
            top_left: ghostty_point_s(tag: GHOSTTY_POINT_VIEWPORT, coord: GHOSTTY_POINT_COORD_EXACT, x: 0, y: UInt32(row)),
            bottom_right: ghostty_point_s(tag: GHOSTTY_POINT_VIEWPORT, coord: GHOSTTY_POINT_COORD_EXACT, x: UInt32(columns - 1), y: UInt32(row)),
            rectangle: false)
        var text = ghostty_text_s()
        guard ghostty_surface_read_text(surface, line, &text) else { return nil }
        defer { ghostty_surface_free_text(surface, &text) }
        return String(decoding: UnsafeRawBufferPointer(start: text.text, count: Int(text.text_len)), as: UTF8.self)
    }

    private func startSelecting(at event: NSEvent) {
        leftButton = .selecting
        hasNewSelection = true
        hasDragSelection = false
        button(event, GHOSTTY_MOUSE_PRESS, GHOSTTY_MOUSE_LEFT, adding: .shift)
    }

    /// Ghostty drops the selection when an input method starts composing.
    private func clearSelection() {
        guard let surface, ghostty_surface_has_selection(surface) else { return }
        " ".withCString { ghostty_surface_preedit(surface, $0, 1) }
        ghostty_surface_preedit(surface, nil, 0)
    }

    /// The selected text, given once per selection so a leftover highlight does not catch later keys.
    func takeSelection() -> String? {
        if hasDragSelection {
            hasDragSelection = false
            let text = readDragSelection()?.trimmingCharacters(in: .whitespacesAndNewlines)
            return text?.isEmpty == false ? text : nil
        }
        guard hasNewSelection, let surface, ghostty_surface_has_selection(surface) else { return nil }
        var text = ghostty_text_s()
        guard ghostty_surface_read_selection(surface, &text) else { return nil }
        defer { ghostty_surface_free_text(surface, &text) }
        let value = String(decoding: UnsafeRawBufferPointer(start: text.text, count: Int(text.text_len)), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        hasNewSelection = false
        return value
    }

    override func rightMouseDown(with event: NSEvent) { button(event, GHOSTTY_MOUSE_PRESS, GHOSTTY_MOUSE_RIGHT) }
    override func rightMouseUp(with event: NSEvent) { button(event, GHOSTTY_MOUSE_RELEASE, GHOSTTY_MOUSE_RIGHT) }

    /// The page the wheel button went down on, until it comes up.
    private var pressedPage: URL?

    /// The wheel button opens a web link in the browser at once, not beside the session. The click stops here:
    /// passed on, tmux would paste at a shell. Anywhere else the program gets it.
    override func otherMouseDown(with event: NSEvent) {
        pressedPage = event.buttonNumber == 2 ? page(under: event) : nil
        if pressedPage == nil { button(event, GHOSTTY_MOUSE_PRESS, GHOSTTY_MOUSE_MIDDLE) }
    }

    override func otherMouseUp(with event: NSEvent) {
        guard let page = pressedPage else { return button(event, GHOSTTY_MOUSE_RELEASE, GHOSTTY_MOUSE_MIDDLE) }
        pressedPage = nil
        // Moved off the link before letting go, it opens nothing, as in a browser.
        if self.page(under: event) == page { NSWorkspace.shared.open(page) }
    }

    /// The page of a link the program marked, or of a web address in the text.
    private func page(under event: NSEvent) -> URL? {
        if let marked = markedAddress(under: event) { return WebLink.url(marked) }
        return linkUnderMouse().flatMap { webPage($0.text) }
    }

    /// The address of a link the program marked, when the text it shows does not say it.
    private func markedAddress(under event: NSEvent) -> String? {
        guard let link = askForLink(at: event) else { return nil }
        // Ghostty also finds plain addresses, but only up to the end of their line; the text is read whole.
        return linkUnderMouse()?.text.contains(link) == true ? nil : link
    }

    /// The link Ghostty knows at the pointer. It tells one only while ⌘ is held, with ⇧ in a program that reads the mouse,
    /// so it is asked as if they were. Going off the terminal first makes it look again at a cell it has looked at,
    /// and going off after makes it let go of the link.
    private func askForLink(at event: NSEvent) -> String? {
        guard let surface else { return nil }
        ghostty_surface_mouse_pos(surface, -1, -1, GHOSTTY_MODS_NONE)
        position(event, adding: [.command, .shift])
        let link = markedLink
        ghostty_surface_mouse_pos(surface, -1, -1, GHOSTTY_MODS_NONE)
        position(event)
        return link
    }

    override func mouseMoved(with event: NSEvent) {
        // The file preview may lie over this terminal; the pointer over it is not the terminal's.
        let point = window?.contentView.map { $0.convert(event.locationInWindow, from: nil) }
        // The pointer over it is not the terminal's: the underline goes, and the cursor is left to the view it is over.
        guard let point, window?.contentView?.hitTest(point)?.isDescendant(of: self) == true else { return leaveText() }
        hasPointer = true
        position(event)
        showLinkUnderMouse()
    }

    override func mouseExited(with event: NSEvent) { leaveText() }

    /// Whether the pointer is on this terminal's text, so the I-beam it set is its own to take back.
    private var hasPointer = false

    /// The I-beam set over the text stays until something sets another cursor, and most of Harbor sets none:
    /// so leaving the text gives the arrow back. A page lying over the terminal sets its own cursor after this.
    private func leaveText() {
        leaveLink()
        guard hasPointer else { return }
        hasPointer = false
        NSCursor.arrow.set()
    }

    private func leaveLink() {
        onLinkHover([])
        guard !linkRects.isEmpty else { return }
        linkRects = []
        window?.invalidateCursorRects(for: self)
    }

    private func showLinkUnderMouse() {
        guard let link = linkUnderMouse() else { return showLink([]) }
        if hoveredWord?.text != link.text {
            hoveredWord = (link.text, namesFile(link.text) || pathToCopy(link.text) != nil)
        }
        showLink(hoveredWord?.isFile == true ? link.rects : [])
    }

    /// Underlines a file under the pointer and turns the pointer into a hand, as a link does in a browser.
    /// The hand is kept in cursor rects over the link only: AppKit resets a cursor that was only set whenever the views
    /// change, as they do when the underline is drawn. The rest of the terminal sets the I-beam as the pointer moves,
    /// so a page or a picture lying over the terminal keeps its own cursor.
    private func showLink(_ rects: [NSRect]) {
        onLinkHover(rects)
        let cursor: NSCursor = rects.isEmpty && markedLink == nil ? .iBeam : .pointingHand
        cursor.set()
        guard rects != linkRects else { return }
        linkRects = rects
        window?.invalidateCursorRects(for: self)
    }

    private var linkRects: [NSRect] = []

    /// A link's rects are its underlines; the hand covers the text above each one.
    override func resetCursorRects() {
        for rect in linkRects {
            addCursorRect(NSRect(x: rect.minX, y: rect.minY, width: rect.width, height: cellSize.height + rect.height), cursor: .pointingHand)
        }
    }
    override func rightMouseDragged(with event: NSEvent) { position(event) }
    override func otherMouseDragged(with event: NSEvent) { position(event) }

    private func button(_ event: NSEvent, _ state: ghostty_input_mouse_state_e, _ button: ghostty_input_mouse_button_e,
                        adding extra: NSEvent.ModifierFlags = []) {
        guard let surface else { return }
        position(event, adding: extra)
        _ = ghostty_surface_mouse_button(surface, state, button, GhosttyInput.mods(event.modifierFlags.union(extra)))
    }

    private func position(_ event: NSEvent, adding extra: NSEvent.ModifierFlags = []) {
        guard let surface else { return }
        let point = convert(event.locationInWindow, from: nil)
        ghostty_surface_mouse_pos(surface, point.x, bounds.height - point.y, GhosttyInput.mods(event.modifierFlags.union(extra)))
    }

    override func scrollWheel(with event: NSEvent) {
        onLinkHover([])
        guard let surface else { return }
        let speed = event.hasPreciseScrollingDeltas ? 2.0 : 1.0
        ghostty_surface_mouse_scroll(surface, event.scrollingDeltaX * speed, event.scrollingDeltaY * speed, GhosttyInput.scrollMods(event))
    }

    // MARK: Drag and drop

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { .copy }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { .copy }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let surface else { return false }
        let board = sender.draggingPasteboard
        let text: String
        if let files = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !files.isEmpty {
            text = files.map { $0.path.replacingOccurrences(of: " ", with: "\\ ") }.joined(separator: " ")
        } else if let string = board.string(forType: .string) {
            text = string
        } else { return false }
        text.withCString { ghostty_surface_paste_text(surface, $0, UInt(text.utf8.count)) }
        return true
    }
}

// MARK: - Input method

extension SurfaceView: NSTextInputClient {
    func hasMarkedText() -> Bool { !markedText.isEmpty }
    func markedRange() -> NSRange { markedText.isEmpty ? NSRange() : NSRange(location: 0, length: markedText.utf16.count) }
    func selectedRange() -> NSRange { NSRange() }
    func validAttributesForMarkedText() -> [NSAttributedString.Key] { [] }
    func attributedSubstring(forProposedRange range: NSRange, actualRange: NSRangePointer?) -> NSAttributedString? { nil }
    func characterIndex(for point: NSPoint) -> Int { 0 }

    func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        markedText = Self.plain(string)
        if pendingText == nil { syncPreedit(clear: true) }
    }

    func unmarkText() {
        guard !markedText.isEmpty else { return }
        markedText = ""
        syncPreedit(clear: true)
    }

    func insertText(_ string: Any, replacementRange: NSRange) {
        let text = Self.plain(string)
        unmarkText()
        if pendingText != nil { pendingText!.append(text) } else if !text.isEmpty { sendCommitted(text, action: GHOSTTY_ACTION_PRESS) }
    }

    func firstRect(forCharacterRange range: NSRange, actualRange: NSRangePointer?) -> NSRect {
        guard let surface, let window else { return .zero }
        var x = 0.0, y = 0.0, width = 0.0, height = 0.0
        ghostty_surface_ime_point(surface, &x, &y, &width, &height)
        let rect = NSRect(x: x, y: bounds.height - y, width: range.length == 0 ? 0 : width, height: max(height, cellSize.height))
        return window.convertToScreen(convert(rect, to: nil))
    }

    private static func plain(_ string: Any) -> String {
        if let attributed = string as? NSAttributedString { return attributed.string }
        return string as! String
    }
}

private extension NSEvent {
    func copy(with flags: NSEvent.ModifierFlags) -> NSEvent {
        NSEvent.keyEvent(with: type, location: locationInWindow, modifierFlags: flags, timestamp: timestamp, windowNumber: windowNumber,
                         context: nil, characters: characters(byApplyingModifiers: flags)!, charactersIgnoringModifiers: charactersIgnoringModifiers!,
                         isARepeat: isARepeat, keyCode: keyCode)!
    }
}
