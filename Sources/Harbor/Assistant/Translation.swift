import AppKit

/// State of the translation window.
@MainActor
final class Translation: ObservableObject, KeyOverlay {
    let source: String
    @Published private(set) var result = ""
    @Published private(set) var isWorking = false
    @Published private(set) var failure: String?
    @Published var request = ""

    private let pool: AssistantPool
    private let onInsert: (String) -> Void
    private let onClose: () -> Void
    private var assistant: AssistantProcess?
    private var startsNewResult = true

    init(source: String, pool: AssistantPool, onInsert: @escaping (String) -> Void, onClose: @escaping () -> Void) {
        self.source = source
        self.pool = pool
        self.onInsert = onInsert
        self.onClose = onClose
    }

    func start() {
        do {
            let assistant = try pool.take()
            assistant.onEvent = { [weak self] event in MainActor.assumeIsolated { self?.receive(event) } }
            self.assistant = assistant
            ask(source)
        } catch { failure = error.localizedDescription }
    }

    /// Enter sends a request. With nothing typed, it copies the result.
    func submit() {
        guard !isWorking, !result.isEmpty else { return }
        let text = request.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(result, forType: .string)
            return close()
        }
        request = ""
        ask(text)
    }

    func insert() {
        guard !isWorking, !result.isEmpty else { return }
        onInsert(result)
        close()
    }

    func close() {
        assistant?.stop()
        assistant = nil
        pool.prepareNext()
        onClose()
    }

    func handle(_ event: NSEvent) -> Bool {
        // The Korean input method finishes the current syllable first.
        if let editor = event.window?.firstResponder as? NSTextView, editor.hasMarkedText() { return false }
        switch Shortcut(event) {
        case Shortcut(53, []): close()
        case Shortcut(36, .command): insert()
        default: return false
        }
        return true
    }

    private func ask(_ text: String) {
        isWorking = true
        failure = nil
        startsNewResult = true
        assistant?.send(text)
    }

    private func receive(_ event: AssistantProcess.Event) {
        switch event {
        case .text(let text):
            if startsNewResult { result = ""; startsNewResult = false }
            result += text
        case .finished: isWorking = false
        case .failed(let message):
            isWorking = false
            failure = message
        }
    }
}
