import SwiftUI

/// Images added to a window, each with a way to take it out again.
struct AttachmentStrip: View {
    @ObservedObject var attachments: Attachments

    var body: some View {
        if !attachments.files.isEmpty {
            HStack(spacing: 10) {
                ForEach(attachments.files, id: \.self) { file in
                    HStack(spacing: 8) {
                        if let image = NSImage(contentsOf: file) {
                            Image(nsImage: image).resizable().aspectRatio(contentMode: .fill).frame(width: 28, height: 28).clipped()
                        }
                        Text(file.lastPathComponent).lineLimit(1).font(.mono(12))
                        Button { attachments.remove(file) } label: { Image(systemName: "xmark").font(.system(size: 10)) }
                            .buttonStyle(.plain).foregroundStyle(Color.theme(\.muted))
                    }
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Color.theme(\.raised))
                }
                Spacer(minLength: 0)
            }
        }
    }
}
