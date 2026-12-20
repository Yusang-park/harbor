import SwiftUI

struct TranslationPanel: View {
    @ObservedObject var translation: Translation
    let modelName: String
    @FocusState private var isFocused: Bool

    var body: some View {
        ZStack {
            Color.black.opacity(0.6).onTapGesture { translation.close() }
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(Labels.translate).fontWeight(.bold)
                    Spacer()
                    Text(modelName).foregroundStyle(Color.theme(\.muted))
                }
                .padding(.horizontal, 24).frame(height: 52)
                HorizontalLine()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text(translation.source).font(.mono(13)).foregroundStyle(Color.theme(\.muted)).textSelection(.enabled)
                        if let failure = translation.failure { Text(failure).foregroundStyle(Color.theme(\.red)) }
                        Text(translation.result.isEmpty && translation.isWorking ? Labels.translating : translation.result)
                            .font(.mono(16)).lineSpacing(5).textSelection(.enabled)
                            .opacity(translation.isWorking ? 0.7 : 1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(24)
                }
                .frame(maxHeight: 620)
                .fixedSize(horizontal: false, vertical: true)
                HorizontalLine()
                TextField("", text: $translation.request, prompt: Text(Labels.requestHint).foregroundStyle(Color.theme(\.dim)))
                    .textFieldStyle(.plain)
                    .focused($isFocused)
                    .onSubmit { translation.submit(); isFocused = true }
                    .padding(.horizontal, 24).frame(height: 52)
                HorizontalLine()
                HStack(spacing: 24) {
                    KeyAction(keys: "Enter", title: translation.request.isEmpty ? Labels.copy : Labels.revise) { translation.submit() }
                    KeyAction(keys: "⌘Enter", title: Labels.insert) { translation.insert() }
                    KeyAction(keys: "Esc", title: Labels.close) { translation.close() }
                }
                .padding(.horizontal, 24).frame(height: 52)
            }
            .frame(width: 1000)
            .background(Color.theme(\.popover))
            .border(Color.theme(\.accent))
        }
        .font(.mono(14))
        .foregroundStyle(Color.theme(\.text))
        .onAppear { isFocused = true }
    }
}
