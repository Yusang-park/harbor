import AppKit
import Quartz
import SwiftUI

/// A file shown beside the sessions: images, PDFs, text and anything else Quick Look can show.
@MainActor
final class FilePreview: NSView {
    static let headerHeight: CGFloat = 37
    private let header: NSHostingView<FilePreviewHeader>
    private let preview = QLPreviewView(frame: .zero, style: .normal)!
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

    func show(_ url: URL?) { preview.previewItem = url as NSURL? }

    /// A click on the file gives it the keys, so Esc or ⌘W closes the file alone.
    var hasKeys: Bool { (window?.firstResponder as? NSView)?.isDescendant(of: self) == true }

    override var acceptsFirstResponder: Bool { true }

    func takeKeys() { window?.makeFirstResponder(self) }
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
                window.makeFirstResponder(self)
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
    }

    override func draw(_ dirtyRect: NSRect) {
        Theme.current.line.setFill()
        NSRect(x: 0, y: 0, width: 1, height: bounds.height).fill()
    }
}

struct FilePreviewHeader: View {
    @ObservedObject var app: AppState

    var body: some View {
        HStack(spacing: 16) {
            Text(app.preview?.lastPathComponent ?? "").lineLimit(1).truncationMode(.middle)
            Spacer()
            if let url = app.preview {
                Button(Labels.openInFinder) { NSWorkspace.shared.activateFileViewerSelecting([url]) }.buttonStyle(.plain)
                    .foregroundStyle(Color.theme(\.muted)).padding(.horizontal, 6).padding(.vertical, 4).hoverable()
            }
            Button { app.preview = nil } label: { Image(systemName: "xmark").frame(width: 24, height: 24).contentShape(Rectangle()) }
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
    private static let previewShare: CGFloat = 0.4
    let main: NSView
    let sidebar: NSView
    let edge = SidebarEdge()
    let preview: FilePreview
    var showsPreview = false { didSet { preview.isHidden = !showsPreview; needsLayout = true } }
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
        needsLayout = true
    }

    override func layout() {
        super.layout()
        let previewWidth = showsPreview && preview.superview === self ? (bounds.width * Self.previewShare).rounded() : 0
        // Everything jumps to its place; Core Animation would stretch each terminal's picture over a quarter second.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        sidebar.frame = NSRect(x: 0, y: 0, width: sidebarWidth, height: bounds.height)
        // The file lies over the right of the sessions: narrowing them would make the agents redraw and lose their scroll.
        main.frame = NSRect(x: sidebarWidth, y: 0, width: bounds.width - sidebarWidth, height: bounds.height)
        if preview.superview === self { preview.frame = NSRect(x: bounds.width - previewWidth, y: 0, width: previewWidth, height: bounds.height) }
        edge.frame = NSRect(x: sidebarWidth - SidebarEdge.width / 2, y: 0, width: SidebarEdge.width, height: bounds.height)
        window?.invalidateCursorRects(for: edge)
    }
}
