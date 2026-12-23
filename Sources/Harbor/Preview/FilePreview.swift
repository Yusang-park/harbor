import AppKit
import Quartz
import WebKit
import SwiftUI

/// Shown beside the sessions: a text file to edit, another file (images, PDFs and anything else Quick Look can show),
/// a web page, or a simulator's screen.
@MainActor
final class FilePreview: NSView {
    static let headerHeight: CGFloat = 37
    private let header: NSHostingView<FilePreviewHeader>
    private let preview = QLPreviewView(frame: .zero, style: .normal)!
    /// An editor, a web page or a simulator's screen, in place of the file view.
    private var other: NSView? {
        didSet {
            if oldValue !== other { oldValue?.removeFromSuperview() }
            if let other, other.superview !== self { addSubview(other, positioned: .below, relativeTo: header) }
            preview.isHidden = other != nil
            needsLayout = true
        }
    }
    private let app: AppState

    init(app: AppState) {
        self.app = app
        header = NSHostingView(rootView: FilePreviewHeader(app: app))
        super.init(frame: .zero)
        header.sizingOptions = []
        addSubview(header)
        addSubview(preview)
        // Opaque, since it lies over the sessions.
        wantsLayer = true
        layer!.backgroundColor = Theme.current.background.cgColor
        preview.shouldCloseWithWindow = false
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    override var isFlipped: Bool { true }

    private lazy var reloadObserver = NotificationCenter.default.addObserver(forName: .reloadPage, object: nil, queue: .main) { [weak self] _ in
        MainActor.assumeIsolated { self?.reload() }
    }

    /// The text file shown, open for editing.
    var editor: FileEditor? { other as? FileEditor }

    /// Editors with edits that are not saved. They are kept as they are, cursor and undo included, until the file is shown again.
    private(set) var unsaved: [URL: FileEditor] = [:] { didSet { app.unsaved = Set(unsaved.keys) } }

    private func openEditor(_ file: URL) -> FileEditor? {
        if editor?.url == file { return editor }
        if let kept = unsaved[file] { return kept }
        guard let editor = FileEditor(file) else { return nil }
        editor.onEdited = { [weak self, unowned editor] in self?.unsaved[file] = editor.isEdited ? editor : nil }
        return editor
    }

    /// The backquote is the dictation key everywhere else; in a file it is a letter code and Markdown cannot do without.
    func typesBackquote() -> Bool {
        guard editor != nil, let field = window?.firstResponder as? NSTextView, field.isDescendant(of: self) else { return false }
        (field as? CodeTextView)?.finishComposing()
        field.insertText("`", replacementRange: field.selectedRange())
        return true
    }

    func show(_ url: URL?) {
        _ = reloadObserver
        switch url.map(PreviewItem.init) {
        case .file(let file):
            other = openEditor(file)
            preview.previewItem = other == nil ? file as NSURL : nil
        case .web(let page):
            preview.previewItem = nil
            let web = other as? WKWebView ?? WKWebView()
            web.navigationDelegate = self
            if web.url != page { web.load(URLRequest(url: page)) }
            other = web
        case .iOSSimulator(let udid):
            preview.previewItem = nil
            guard (other as? DeviceScreenView)?.deviceID != udid else { break }
            other = IOSSimulator(udid: udid).map { DeviceScreenView(device: $0) } ?? NSHostingView(rootView: DeviceMessage(text: Labels.simulatorNotShown))
        case .android(let avd):
            preview.previewItem = nil
            guard (other as? DeviceScreenView)?.deviceID != avd else { break }
            do { other = DeviceScreenView(device: try AndroidEmulator(avd: avd)) } catch {
                let reason = error as? AndroidEmulator.Failure
                other = NSHostingView(rootView: DeviceMessage(text: reason == .noControl ? Labels.emulatorNoControl : Labels.emulatorNotStarted))
            }
        case nil:
            preview.previewItem = nil
            other = nil
        }
    }

    /// ⌘R loads the open page again.
    func reload() { (other as? WKWebView)?.reload() }

    /// Whether the phone took the key to edit its text.
    func editsOnDevice(_ event: NSEvent) -> Bool { (other as? DeviceScreenView)?.edit(event) == true }

    /// The simulator's screen or the web page takes the keys, so typing goes to it.
    /// Without one that takes them, a file or a message in its place, the pane keeps them itself, so ⌘W is not the session's.
    func takeKeys() { window?.makeFirstResponder(editor?.text ?? other.flatMap { $0.acceptsFirstResponder ? $0 : nil } ?? self) }

    /// A click on the file gives it the keys, so Esc or ⌘W closes the file alone.
    var hasKeys: Bool { (window?.firstResponder as? NSView)?.isDescendant(of: self) == true }

    override var acceptsFirstResponder: Bool { true }

    private var responder: NSKeyValueObservation?

    /// Any click inside the file, on its header or on the picture, gives it the keys.
    private var clicks: Any?
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let clicks { NSEvent.removeMonitor(clicks) }
        // The picture itself may take the keys after the click, so the outline follows the window's responder.
        responder = window?.observe(\.firstResponder) { [weak self] _, _ in
            MainActor.assumeIsolated { self.map { $0.showsKeys($0.hasKeys) } }
        }
        clicks = window.map { window in
            NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
                guard let self, event.window === window, !self.isHiddenOrHasHiddenAncestor,
                      self.bounds.contains(self.convert(event.locationInWindow, from: nil)) else { return event }
                // A page or phone that has them already keeps them: losing them for a moment takes the cursor out of the text being typed.
                if !self.hasKeys { self.takeKeys() }
                return event
            }
        }
    }

    /// An accent outline while the file has the keys, as a session has.
    private let outline = CALayer()
    private func showsKeys(_ shows: Bool) {
        if outline.superlayer == nil {
            wantsLayer = true
            outline.borderColor = Theme.current.accent.cgColor
            // The outline jumps on and off and to its new size, as a session's does.
            outline.actions = ["borderWidth": NSNull(), "bounds": NSNull(), "position": NSNull(), "frame": NSNull(), "hidden": NSNull()]
            outline.zPosition = 10
            layer?.addSublayer(outline)
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        outline.frame = bounds
        outline.borderWidth = shows ? 1 : 0
        CATransaction.commit()
    }

    override func layout() {
        super.layout()
        header.frame = NSRect(x: 0, y: 0, width: bounds.width, height: Self.headerHeight)
        outline.frame = bounds
        preview.frame = NSRect(x: 0, y: Self.headerHeight, width: bounds.width, height: bounds.height - Self.headerHeight)
        other?.frame = preview.frame
    }

    override func draw(_ dirtyRect: NSRect) {
        Theme.current.line.setFill()
        NSRect(x: 0, y: 0, width: 1, height: bounds.height).fill()
    }
}

extension FilePreview: WKNavigationDelegate {
    /// WebKit's number for the wheel button.
    private static let wheelButton = 4

    /// The wheel button on a link in the page opens it in the browser, as it does in a session. A link that asks for
    /// a window of its own opens in this pane, which has no other.
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        guard action.navigationType == .linkActivated, let url = action.request.url, case .web = PreviewItem(url),
              action.buttonNumber == Self.wheelButton || action.targetFrame == nil else { return decisionHandler(.allow) }
        decisionHandler(.cancel)
        if action.buttonNumber == Self.wheelButton { NSWorkspace.shared.open(url) } else { webView.load(action.request) }
    }
}

extension Notification.Name {
    /// The header's reload button, heard by the pane that shows the page.
    static let reloadPage = Notification.Name("HarborReloadPage")
    /// The header's save button, and its × that closes the pane, heard by the app.
    static let saveFile = Notification.Name("HarborSaveFile")
    static let closePreview = Notification.Name("HarborClosePreview")
    /// The header's button that turns the shown phone off, heard by the app.
    static let turnOffDevice = Notification.Name("HarborTurnOffDevice")
}

struct FilePreviewHeader: View {
    @ObservedObject var app: AppState

    private var title: String {
        switch app.preview.map(PreviewItem.init) {
        case .file(let url): (app.unsaved.contains(url) ? "● " : "") + url.lastPathComponent
        case .web(let url): url.absoluteString
        case .iOSSimulator, .android, nil: ""
        }
    }

    var body: some View {
        HStack(spacing: 16) {
            if let shown = app.preview, PreviewItem(shown).isDevice {
                // One tab for each phone: running iOS Simulators and every Android emulator, dim while off. The open one is marked;
                // ⌘⇧← and ⌘⇧→ go along them while the screen has the keys.
                HStack(spacing: 4) {
                    Text("⌘⇧←→").foregroundStyle(Color.theme(\.dim)).padding(.trailing, 4)
                    ForEach(DeviceEntry.all(turningOff: app.turningOff)) { device in
                        Button { app.preview = device.url } label: {
                            Text(device.name).lineLimit(1).padding(.horizontal, 10).padding(.vertical, 4)
                                .background(device.url == shown ? Color.theme(\.raised) : .clear)
                                .overlay(alignment: .bottom) { if device.url == shown { Color.theme(\.accent).frame(height: 2) } }
                        }
                        .buttonStyle(.plain).foregroundStyle(Color.theme(device.url == shown ? \.text : device.isRunning ? \.muted : \.dim)).hoverable()
                    }
                }
            } else {
                Text(title).lineLimit(1).truncationMode(.middle)
            }
            Spacer()
            switch app.preview.map(PreviewItem.init) {
            case .file(let url):
                if app.unsaved.contains(url) {
                    Button(Labels.save + "  ⌘S") { NotificationCenter.default.post(name: .saveFile, object: nil) }.buttonStyle(.plain)
                        .foregroundStyle(Color.theme(\.accent)).padding(.horizontal, 6).padding(.vertical, 4).hoverable()
                }
                Button(Labels.openInFinder + "  ⌘O") { NSWorkspace.shared.activateFileViewerSelecting([url]) }.buttonStyle(.plain)
                    .foregroundStyle(Color.theme(\.muted)).padding(.horizontal, 6).padding(.vertical, 4).hoverable()
            case .web(let url):
                Button { NotificationCenter.default.post(name: .reloadPage, object: nil) } label: {
                    HStack(spacing: 6) { Image(systemName: "arrow.clockwise"); Text("⌘R").foregroundStyle(Color.theme(\.dim)) }
                }
                .buttonStyle(.plain).foregroundStyle(Color.theme(\.muted)).padding(.horizontal, 6).padding(.vertical, 4).hoverable()
                Button(Labels.openInBrowser + "  ⌘O") { NSWorkspace.shared.open(url) }.buttonStyle(.plain)
                    .foregroundStyle(Color.theme(\.muted)).padding(.horizontal, 6).padding(.vertical, 4).hoverable()
            case .iOSSimulator, .android:
                Button(Labels.turnOffDevice + "  ⌘W") { NotificationCenter.default.post(name: .turnOffDevice, object: nil) }.buttonStyle(.plain)
                    .foregroundStyle(Color.theme(\.muted)).padding(.horizontal, 6).padding(.vertical, 4).hoverable()
            case nil: EmptyView()
            }
            Button { NotificationCenter.default.post(name: .closePreview, object: nil) } label: { Image(systemName: "xmark").frame(width: 24, height: 24).contentShape(Rectangle()) }
                .help("Esc")
                .buttonStyle(.plain).foregroundStyle(Color.theme(\.muted)).hoverable()
        }
        .font(.mono(13))
        .foregroundStyle(Color.theme(\.text))
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.theme(\.deep))
        .overlay(alignment: .bottom) { HorizontalLine() }
    }
}

/// The area under the top rows: the sessions or another screen, with a file beside them when one is open.
@MainActor
final class CenterView: NSView {
    let main: NSView
    let sidebar: NSView
    let edge = SidebarEdge()
    let preview: FilePreview
    /// A view over the sessions, such as a file split with the session that opened it.
    var cover: NSView? {
        didSet {
            if oldValue !== cover { oldValue?.removeFromSuperview() }
            if let cover { addSubview(cover, positioned: .below, relativeTo: edge) }
            needsLayout = true
        }
    }
    /// The sidebar pushes the sessions over rather than covering them; zero while it is closed.
    /// Called just before the sessions are pushed over, to hide their redraw.
    var willResizeMain: () -> Void = {}
    var sidebarWidth: CGFloat = 0 {
        willSet { if newValue != sidebarWidth { willResizeMain() } }
        didSet {
            sidebar.isHidden = sidebarWidth == 0
            edge.isHidden = sidebarWidth == 0
            needsLayout = true
        }
    }

    init(main: NSView, sidebar: NSView, preview: FilePreview) {
        self.main = main
        self.sidebar = sidebar
        self.preview = preview
        super.init(frame: .zero)
        [sidebar, main, preview, edge].forEach(addSubview)
        preview.isHidden = true
        sidebar.isHidden = true
        edge.isHidden = true
        edge.currentWidth = { [unowned self] in sidebarWidth }
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    override var isFlipped: Bool { true }

    /// The file comes back beside the sessions after it was shown in a waiting session's panel.
    func reclaimPreview() {
        guard preview.superview !== self else { return }
        preview.removeFromSuperview()
        addSubview(preview, positioned: .below, relativeTo: edge)
        preview.isHidden = true
    }

    override func layout() {
        super.layout()
        // Everything jumps to its place; Core Animation would stretch each terminal's picture over a quarter second.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        sidebar.frame = NSRect(x: 0, y: 0, width: sidebarWidth, height: bounds.height)
        main.frame = NSRect(x: sidebarWidth, y: 0, width: bounds.width - sidebarWidth, height: bounds.height)
        cover?.frame = main.frame
        edge.frame = NSRect(x: sidebarWidth - SidebarEdge.width / 2, y: 0, width: SidebarEdge.width, height: bounds.height)
        window?.invalidateCursorRects(for: edge)
    }
}
