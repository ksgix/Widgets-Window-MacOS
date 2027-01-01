// The command line as you see it: the line, then what came out, and what the keys do.
import AppKit
import SwiftUI

struct LineView: View {
    @ObservedObject var model: LineModel
    @FocusState private var focused: Bool
    @State private var height: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            card.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { LineWindow.shared.fit($0) }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, LinePlace.side).padding(.top, LinePlace.above).padding(.bottom, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.colorScheme, .dark)
        .onAppear { focused = true }
        .onChange(of: model.focus) { _, _ in DispatchQueue.main.async { focused = true } }
    }

    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return VStack(spacing: 0) {
            line
            if model.showsMore {
                Divider().opacity(0.4)
                more.transition(.opacity)
            }
        }
        .background { Frosted().overlay(Color(white: 0.05).opacity(0.62)) }
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(0.13), lineWidth: 1))
        .shadow(color: .black.opacity(0.38), radius: 16, y: 8)
        .animation(.spring(response: 0.28, dampingFraction: 0.9), value: model.showsMore)
        .animation(.spring(response: 0.28, dampingFraction: 0.9), value: height)
    }

    // MARK: The line

    private var line: some View {
        HStack(spacing: 12) {
            sign.frame(width: 20)
            field
                .textFieldStyle(.plain)
                .font(.system(size: 19, weight: .regular, design: .monospaced))
                .focused($focused)
                .onSubmit { model.submit(); DispatchQueue.main.async { focused = true } }
                .autocorrectionDisabled()
            Text(LineWords.short(model.folder))
                .font(.system(size: 12, weight: .medium, design: .monospaced)).foregroundStyle(.secondary)
                .lineLimit(1).truncationMode(.head)
                .padding(.horizontal, 9).padding(.vertical, 4)
                .background(Capsule().fill(.white.opacity(0.08)))
                .frame(maxWidth: 200, alignment: .trailing)
                .fixedSize(horizontal: true, vertical: false)
                .help(model.folder)
        }
        .padding(.horizontal, 18)
        .frame(height: LinePlace.line)
    }

    @ViewBuilder private var field: some View {
        if model.secret { SecureField("Password", text: $model.typed) } else {
            TextField(model.running ? "Answer \(model.command.prefix(24))" : "Type a command", text: $model.typed)
        }
    }

    @ViewBuilder private var sign: some View {
        if model.running { ProgressView().controlSize(.small) } else {
            Image(systemName: model.secret ? "key.fill" : "chevron.right")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(model.status.map { $0 == 0 } ?? true ? CardStyle.green : Battery.orange)
        }
    }

    // MARK: Under it

    private var more: some View {
        VStack(alignment: .leading, spacing: 0) {
            if model.cut {
                Text("The first lines aren’t shown.").font(.caption).foregroundStyle(.secondary).padding(.horizontal, 18).padding(.top, 10)
            }
            if model.hasOutput {
                LineOutput(text: model.output, height: $height)
                    .frame(height: min(400, max(24, height)))
                    .padding(.leading, 13).padding(.trailing, 6).padding(.vertical, 10)
            }
            if model.needsWindow { window }
            if let note = model.note {
                Text(note).font(.system(size: 12, design: .monospaced)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 18).padding(.vertical, 10)
            }
            foot
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var window: some View {
        HStack {
            Text("This one needs a window of its own.").font(.system(size: 13))
            Spacer()
            Button("Open in Terminal") { model.handOff(model.command) }.disabled(model.running)
        }
        .padding(.horizontal, 18).padding(.vertical, 12)
    }

    private var foot: some View {
        HStack(spacing: 14) {
            Text(said).foregroundStyle((model.status ?? 0) == 0 ? AnyShapeStyle(.secondary) : AnyShapeStyle(Battery.orange))
            Spacer()
            ForEach(keys, id: \.0) { key, what in
                HStack(spacing: 4) {
                    Text(key).fontWeight(.semibold)
                    Text(what).foregroundStyle(.secondary)
                }
            }
        }
        .font(.system(size: 11))
        .padding(.horizontal, 18).padding(.bottom, 10).padding(.top, model.hasOutput || model.needsWindow || model.note != nil ? 2 : 10)
    }

    private var said: String {
        if model.running { return "Running" }
        guard let s = model.status, !model.needsWindow else { return "" }
        let time = model.took < 1 ? "" : " in \(model.took < 60 ? String(format: "%.1f s", model.took) : Int(model.took).durationText)"
        if s == 0 { return "Done" + time }
        return s == 130 ? "Stopped" : s == 127 ? "Not found" : "Ended with \(s)" + time
    }

    private var keys: [(String, String)] {
        if model.running { return [("⌃C", "stop"), ("esc", "hide")] }
        return [("⌘↩", "in Terminal"), ("⌘K", "clear"), ("esc", "close")]
    }
}

/// The output: text you can select and copy, that stays at the end while more comes.
private struct LineOutput: NSViewRepresentable {
    let text: NSAttributedString
    @Binding var height: CGFloat

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        if let t = scroll.documentView as? NSTextView {
            t.isEditable = false
            t.isSelectable = true
            t.drawsBackground = false
            t.textContainerInset = NSSize(width: 0, height: 2)
            t.textContainer?.lineFragmentPadding = 5
            t.isAutomaticLinkDetectionEnabled = false
        }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let t = scroll.documentView as? NSTextView, let storage = t.textStorage, !storage.isEqual(to: text) else { return }
        let atEnd = scroll.contentView.bounds.maxY >= t.frame.height - 30
        let selected = t.selectedRange()
        storage.setAttributedString(text)
        if selected.length > 0, NSMaxRange(selected) <= storage.length { t.setSelectedRange(selected) }
        // Long output fills the space anyway, so only a short one is measured.
        var tall: CGFloat = 1000
        if storage.length < 6000, let layout = t.layoutManager, let container = t.textContainer {
            layout.ensureLayout(for: container)
            tall = layout.usedRect(for: container).height + 6
        }
        DispatchQueue.main.async {
            if abs(tall - height) > 0.5 { height = tall }
            if atEnd { t.scrollToEndOfDocument(nil) }
        }
    }
}
