import AppKit
import GhosttyKit

/// Owns the Ghostty runtime and turns its callbacks into Harbor actions.
@MainActor
final class GhosttyEngine {
    let app: ghostty_app_t
    private(set) var config: ghostty_config_t
    private let store: WorkspaceStore
    private static var shared: GhosttyEngine!

    init(store: WorkspaceStore, fontSize: Double?) {
        self.store = store
        setenv("GHOSTTY_RESOURCES_DIR", Paths.ghosttyResources.path, 1)
        guard ghostty_init(UInt(CommandLine.argc), CommandLine.unsafeArgv) == GHOSTTY_SUCCESS else { fatalError("Ghostty failed to initialize") }
        let config = Self.makeConfig(fontSize: fontSize)
        self.config = config

        var runtime = ghostty_runtime_config_s(
            userdata: nil,
            supports_selection_clipboard: false,
            wakeup_cb: { _ in DispatchQueue.main.async { GhosttyEngine.shared.tick() } },
            action_cb: { _, target, action in GhosttyEngine.receive(target, action) },
            read_clipboard_cb: { userdata, _, state, mimes, count, _ in
                GhosttyEngine.readClipboard(userdata, state, mimes, count)
            },
            confirm_read_clipboard_cb: { userdata, confirm, state, request in
                GhosttyEngine.confirmClipboard(userdata, confirm, state, request)
            },
            write_clipboard_cb: { _, _, contents, count, _ in
                if let contents { Clipboard.write(contents, count: count) }
            },
            close_surface_cb: { userdata, isAlive in
                let view = SurfaceView.from(userdata)
                DispatchQueue.main.async { view.onClose(isAlive) }
            }
        )
        guard let app = ghostty_app_new(&runtime, config) else { fatalError("Ghostty failed to start") }
        self.app = app
        GhosttyEngine.shared = self
        ghostty_app_set_focus(app, NSApp.isActive)
    }

    func setFocused(_ focused: Bool) { ghostty_app_set_focus(app, focused) }

    /// The person's Ghostty config, Harbor's theme on top, then the font size chosen in Harbor, if any.
    private static func makeConfig(fontSize: Double?) -> ghostty_config_t {
        guard let config = ghostty_config_new() else { fatalError("Ghostty failed to initialize") }
        ghostty_config_load_default_files(config)
        ghostty_config_load_recursive_files(config)
        Paths.theme.path.withCString { ghostty_config_load_file(config, $0) }
        if let fontSize {
            do {
                try "font-size = \(fontSize)\n".write(to: Paths.fontConfig, atomically: true, encoding: .utf8)
                Paths.fontConfig.path.withCString { ghostty_config_load_file(config, $0) }
            } catch { NSLog("Harbor could not write the font size: \(error)") }
        }
        ghostty_config_finalize(config)
        return config
    }

    /// The font size in the person's own Ghostty config.
    static func configuredFontSize() -> Double {
        let config = makeConfig(fontSize: nil)
        defer { ghostty_config_free(config) }
        var size: Float = 0
        _ = ghostty_config_get(config, &size, "font-size", UInt("font-size".utf8.count))
        return Double(size)
    }

    /// Changes the font size of every terminal.
    func setFontSize(_ size: Double?) {
        let next = Self.makeConfig(fontSize: size)
        ghostty_app_update_config(app, next)
        let previous = config
        config = next
        ghostty_config_free(previous)
    }
    private func tick() { ghostty_app_tick(app) }

    // MARK: Callbacks

    private nonisolated static func readClipboard(_ userdata: UnsafeMutableRawPointer?, _ state: UnsafeMutableRawPointer?,
                                                  _ mimes: UnsafePointer<UnsafePointer<CChar>?>?, _ count: Int) -> ghostty_clipboard_read_result_e {
        let wantsText = (0..<count).contains { index in
            guard let mime = mimes?[index] else { return false }
            return String(cString: mime).hasPrefix("text/plain")
        }
        guard wantsText, let text = Clipboard.pasteText() else { return GHOSTTY_CLIPBOARD_READ_UNAVAILABLE }
        return MainActor.assumeIsolated {
            guard let surface = SurfaceView.from(userdata).surface else { return GHOSTTY_CLIPBOARD_READ_UNSUPPORTED }
            Clipboard.complete(surface, text: text, state: state, confirmed: false)
            return GHOSTTY_CLIPBOARD_READ_STARTED
        }
    }

    /// A paste the person asked for goes through. Programs may not read the clipboard by themselves.
    private nonisolated static func confirmClipboard(_ userdata: UnsafeMutableRawPointer?, _ confirm: UnsafePointer<ghostty_clipboard_confirm_s>?,
                                                     _ state: UnsafeMutableRawPointer?, _ request: ghostty_clipboard_request_e) {
        MainActor.assumeIsolated {
            guard let surface = SurfaceView.from(userdata).surface else { return }
            guard request == GHOSTTY_CLIPBOARD_REQUEST_PASTE, let confirm, confirm.pointee.contents_len > 0,
                  let content = confirm.pointee.contents?.pointee else {
                return ghostty_surface_deny_clipboard_request(surface, state)
            }
            let text = String(decoding: UnsafeRawBufferPointer(start: content.data, count: content.len), as: UTF8.self)
            Clipboard.complete(surface, text: text, state: state, confirmed: true)
        }
    }

    private nonisolated static func receive(_ target: ghostty_target_s, _ action: ghostty_action_s) -> Bool {
        guard Thread.isMainThread else { return false }
        return MainActor.assumeIsolated { shared.perform(target, action) }
    }

    private func perform(_ target: ghostty_target_s, _ action: ghostty_action_s) -> Bool {
        let delegate = NSApp.delegate as! AppDelegate
        switch action.tag {
        case GHOSTTY_ACTION_QUIT: NSApp.terminate(nil)
        case GHOSTTY_ACTION_NEW_TAB: delegate.newTab()
        case GHOSTTY_ACTION_NEW_WINDOW: delegate.openFolder()
        case GHOSTTY_ACTION_CLOSE_TAB, GHOSTTY_ACTION_CLOSE_WINDOW: delegate.closeFocused()
        case GHOSTTY_ACTION_GOTO_TAB: gotoTab(action.action.goto_tab)
        case GHOSTTY_ACTION_NEW_SPLIT: split(action.action.new_split)
        case GHOSTTY_ACTION_GOTO_SPLIT: gotoSplit(action.action.goto_split)
        case GHOSTTY_ACTION_TOGGLE_FULLSCREEN: NSApp.keyWindow?.toggleFullScreen(nil)
        case GHOSTTY_ACTION_OPEN_URL:
            let link = action.action.open_url
            let text = String(decoding: UnsafeRawBufferPointer(start: link.url, count: Int(link.len)), as: UTF8.self)
            guard let url = URL(string: text), url.scheme != nil else { return false }
            // A web page opens beside its session, as a file does; anything else goes to its own app.
            if ["http", "https"].contains(url.scheme), let view = view(of: target) { view.onWordClick(url.absoluteString) } else { NSWorkspace.shared.open(url) }
        case GHOSTTY_ACTION_MOUSE_OVER_LINK:
            // A link the program marked (OSC 8), whose shown text may be no address at all.
            let link = action.action.mouse_over_link
            let text = link.url.map { String(decoding: UnsafeRawBufferPointer(start: $0, count: Int(link.len)), as: UTF8.self) } ?? ""
            view(of: target)?.markedLink = text.isEmpty ? nil : text
        case GHOSTTY_ACTION_SHOW_CHILD_EXITED:
            // Close the slot at once instead of waiting for a key.
            guard let view = view(of: target) else { return false }
            DispatchQueue.main.async { view.onClose(false) }
        case GHOSTTY_ACTION_CELL_SIZE:
            let size = action.action.cell_size
            view(of: target)?.setCellSize(width: size.width, height: size.height)
        default: return false
        }
        return true
    }

    private func view(of target: ghostty_target_s) -> SurfaceView? {
        guard target.tag == GHOSTTY_TARGET_SURFACE, let surface = target.target.surface else { return nil }
        return SurfaceView.from(ghostty_surface_userdata(surface))
    }

    private func gotoTab(_ tab: ghostty_action_goto_tab_e) {
        switch tab {
        case GHOSTTY_GOTO_TAB_PREVIOUS: store.stepTab(by: -1)
        case GHOSTTY_GOTO_TAB_NEXT: store.stepTab(by: 1)
        case GHOSTTY_GOTO_TAB_LAST: store.selectTab(index: store.tabs.count - 1)
        default: store.selectTab(index: Int(tab.rawValue) - 1)
        }
    }

    private func split(_ direction: ghostty_action_split_direction_e) {
        switch direction {
        case GHOSTTY_SPLIT_DIRECTION_UP, GHOSTTY_SPLIT_DIRECTION_DOWN: store.splitFocused()
        default: store.addSession()
        }
    }

    private func gotoSplit(_ direction: ghostty_action_goto_split_e) {
        switch direction {
        case GHOSTTY_GOTO_SPLIT_UP: store.moveFocus(.up)
        case GHOSTTY_GOTO_SPLIT_DOWN: store.moveFocus(.down)
        case GHOSTTY_GOTO_SPLIT_LEFT, GHOSTTY_GOTO_SPLIT_PREVIOUS: store.moveFocus(.left)
        default: store.moveFocus(.right)
        }
    }
}
