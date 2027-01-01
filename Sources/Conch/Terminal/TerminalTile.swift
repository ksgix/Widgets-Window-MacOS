// The terminal widget: a real terminal, in your own shell. In the gallery and in made-up data it's
// only a drawing of one, and nothing runs.
import SwiftUI

extension Catalog {
    static let terminalWidgets: [WidgetSpec] = [
        WidgetSpec("terminal", "Terminal", "terminal.fill", .code, "A real terminal that goes on while the widgets are closed", size: (6, 4), least: (3, 2), most: (22, 13), scales: false, leans: false,
                   keywords: "shell command line console ssh python zsh bash vim tmux",
                   options: [WidgetOption(id: "folder", title: "Start in", form: .file(folders: true)),
                             .text("first", "Type this first", "ssh me@server", note: "Typed for you each time it starts. Both of these count from the next start: type exit, then press Return."),
                             .text("font", "Font", "SF Mono", note: "For signs in your prompt, the name of a font that has them, such as MesloLGS NF.")]) { c in
            if c.feeds.sample || Demo.isOn {
                TerminalPicture()
            } else {
                TerminalTile(session: Terms.shared.session(c.id), folder: c.options["folder"], first: c.options["first"], font: c.options["font"])
            }
        },
    ]
}

private struct TerminalTile: View {
    @ObservedObject var session: TermSession
    let folder: String, first: String, font: String
    @Environment(\.unit) private var u
    @Environment(\.edge) private var edge

    var body: some View {
        TerminalFrame(title: session.program ?? "Terminal", place: LineWords.short(session.folder), on: session.runs) {
            TermPlace(session: session, folder: folder, first: first, font: font, size: 12.5 * u)
        }
        .overlay(alignment: .bottomTrailing) {
            if session.failed || session.status != nil {
                HStack(spacing: 10 * u) {
                    Text(session.failed ? "macOS couldn’t start another terminal session." : session.status == 0 ? "It ended." : "It ended with \(session.status ?? 0).").font(.system(size: 13 * u)).foregroundStyle(.white)
                    Button("Start again") { session.again() }.buttonStyle(TileButton()).foregroundStyle(.white)
                }
                .padding(.leading, 14 * u).padding(8 * u).background(.black.opacity(0.75), in: Capsule()).padding(12 * u)
            }
        }
        // Where the keyboard goes.
        .overlay {
            RoundedRectangle(cornerRadius: 26 * edge, style: .continuous).strokeBorder(.white.opacity(session.typing ? 0.45 : 0), lineWidth: 1.5)
                .allowsHitTesting(false).animation(.easeOut(duration: 0.15), value: session.typing)
        }
    }
}

/// The line above, and the terminal below it.
private struct TerminalFrame<Inside: View>: View {
    let title: String, place: String, on: Bool
    @ViewBuilder let inside: () -> Inside
    @Environment(\.unit) private var u
    @Environment(\.carry) private var carry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8 * u) {
                Circle().fill(on ? Palette.green : .white.opacity(0.3)).frame(width: 8 * u, height: 8 * u)
                Text(title).font(.system(size: 14 * u, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 4 * u)
                Text(place).font(.system(size: 12 * u)).foregroundStyle(.quiet).lineLimit(1).truncationMode(.head)
            }
            // Its top bar, to hold it by.
            .padding(.top, 14 * u).padding(.horizontal, 16 * u).padding(.bottom, 8 * u)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 4, coordinateSpace: .global).onChanged { carry?.by($0.translation) }.onEnded { _ in carry?.drop() }, including: carry == nil ? .none : .all)
            inside().padding(.horizontal, 16 * u).padding(.bottom, 12 * u).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        // Text over a bright desktop needs more shade than other widgets.
        .foregroundStyle(.white).background(.black.opacity(0.3)).glass()
    }
}

private struct TerminalPicture: View {
    @Environment(\.unit) private var u

    var body: some View {
        TerminalFrame(title: "ssh", place: "~/Code/conch", on: true) {
            VStack(alignment: .leading, spacing: 3 * u) {
                line("~/Code/conch", "git status -s")
                Text(" M README.md").foregroundStyle(Palette.red)
                line("~/Code/conch", "python3 -c 'print(2**64)'")
                Text("18446744073709551616")
                line("~/Code/conch", "ssh me@server")
                Text("Welcome. 3 updates are waiting.").foregroundStyle(.quiet)
                HStack(spacing: 7 * u) { Text("me@server").foregroundStyle(Palette.green); Text("$"); Rectangle().fill(.white.opacity(0.85)).frame(width: 7.5 * u, height: 15 * u) }
            }
            .font(.system(size: 12.5 * u, design: .monospaced)).lineLimit(1).fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: 0, maxHeight: .infinity, alignment: .top).clipped()
        }
    }

    private func line(_ place: String, _ command: String) -> some View {
        HStack(spacing: 7 * u) { Text(place).foregroundStyle(Palette.blue); Text("%").foregroundStyle(.quiet); Text(command) }
    }
}

// MARK: - The terminal's place in the window

/// The terminal itself outlives the window: each time the widgets open, it moves into its new place.
private struct TermPlace: NSViewRepresentable {
    let session: TermSession
    let folder: String, first: String, font: String, size: CGFloat

    func makeNSView(context: Context) -> TermBox { TermBox(session) }
    func updateNSView(_ box: TermBox, context: Context) {
        session.place = folder
        session.first = first
        session.screen.write(in: font, size: size)
        box.needsLayout = true
    }
}

final class TermBox: NSView {
    private let session: TermSession

    init(_ session: TermSession) {
        self.session = session
        super.init(frame: .zero)
        clipsToBounds = true
    }
    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window else { return }
        addSubview(session.screen)
        needsLayout = true
        // You were typing here when the widgets closed.
        guard Terms.shared.last == session.id else { return }
        DispatchQueue.main.async { [weak self, weak window] in
            guard let self, let window, self.window === window, session.screen.superview === self else { return }
            window.makeFirstResponder(session.screen)
        }
    }

    override func layout() {
        super.layout()
        // On its way in or out it has no size yet, and the program shouldn't hear about that.
        guard session.screen.superview === self, bounds.width > 60, bounds.height > 30 else { return }
        if session.screen.frame != bounds { session.screen.frame = bounds }
        // Now that it knows how large it is. Not right away, as the widget is still being drawn.
        if window != nil, !session.runs { DispatchQueue.main.async { [session] in session.begin() } }
    }
}
