// What every card in the bar shares: the look, and the layout of its mini window.
import AppKit
import SwiftUI

// MARK: - Look

private struct AnimationsPausedKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True while nobody can see the bar (hidden, screen asleep or locked): the sky and
    /// scrolling titles stop drawing.
    var cardAnimationsPaused: Bool {
        get { self[AnimationsPausedKey.self] }
        set { self[AnimationsPausedKey.self] = newValue }
    }

    /// True while the pointer is on the bar or a mini window is open: the sky and the music
    /// bars move and long titles scroll. Otherwise they rest, to save battery.
    /// Defaults to true, so the mini window (outside the bar) is always lively.
    var cardsLively: Bool {
        get { self[LivelyKey.self] }
        set { self[LivelyKey.self] = newValue }
    }
}

private struct LivelyKey: EnvironmentKey {
    static let defaultValue = true
}

/// Colours and proportions of the card bar, taken from the reference design:
/// a near-black bar holding rounded dark-grey cards.
enum CardStyle {
    static let cardFill = LinearGradient(colors: [Color(white: 0.165), Color(white: 0.13)], startPoint: .top, endPoint: .bottom)
    static let stroke = Color.white.opacity(0.07)
    static let secondary = Color.white.opacity(0.5)
    static let green = Color(red: 0.19, green: 0.82, blue: 0.35)
    static func radius(_ h: CGFloat) -> CGFloat { (h * 0.22).rounded() }
    /// A font size that scales with the card but never gets too small to read.
    static func text(_ h: CGFloat, _ k: CGFloat, min m: CGFloat = 9) -> CGFloat { max(m, (h * k).rounded()) }
}

/// The rounded card every widget sits on.
struct CardBackground: View {
    let h: CGFloat
    var body: some View {
        RoundedRectangle(cornerRadius: CardStyle.radius(h), style: .continuous)
            .fill(CardStyle.cardFill)
            .overlay(RoundedRectangle(cornerRadius: CardStyle.radius(h), style: .continuous).strokeBorder(CardStyle.stroke, lineWidth: 1))
    }
}

/// The mini window's frosted background.
struct Frosted: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .hudWindow
        v.blendingMode = .behindWindow
        v.state = .active
        // Always dark: the text on top is white, and in light mode the frost would be too.
        v.appearance = NSAppearance(named: .darkAqua)
        return v
    }
    func updateNSView(_ v: NSVisualEffectView, context: Context) {}
}

/// Standard layout for a mini window: title row, then content.
struct DetailCard<Content: View>: View {
    let title: String
    var action: (label: String, run: () -> Void)?
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title).font(.system(size: 13, weight: .bold)).foregroundStyle(.secondary)
                Spacer()
                if let action {
                    Button(action.label, action: action.run).buttonStyle(.link).font(.system(size: 12))
                }
            }
            content
        }
        .padding(16)
        .frame(width: 300, alignment: .leading)
        .environment(\.colorScheme, .dark)
    }
}

/// A line of text that glides along when it is too long for its place.
struct Marquee: View {
    let text: String
    let font: Font
    let color: Color
    @State private var textWidth: CGFloat = 0
    @Environment(\.cardAnimationsPaused) private var paused
    @Environment(\.cardsLively) private var lively

    var body: some View {
        Text(text).font(font).lineLimit(1).opacity(0)       // sets the height; width comes from the parent
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .leading) {
                GeometryReader { g in
                    let overflow = max(0, textWidth - g.size.width)
                    if overflow > 0 {
                        // 30 fps is smooth enough for scrolling text, at a fraction of the CPU of display rate.
                        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: paused || !lively)) { ctx in
                            label.offset(x: paused || !lively ? 0 : -Self.offset(overflow, ctx.date.timeIntervalSinceReferenceDate))
                        }
                        .frame(width: g.size.width, height: g.size.height, alignment: .leading)
                        .mask(LinearGradient(stops: [.init(color: paused || !lively ? .black : .clear, location: 0), .init(color: .black, location: 0.06),
                                                     .init(color: .black, location: 0.9), .init(color: .clear, location: 1)],
                                             startPoint: .leading, endPoint: .trailing))
                    } else {
                        label
                    }
                }
            }
            .clipped()
    }

    private var label: some View {
        Text(text).font(font).foregroundStyle(color).lineLimit(1).fixedSize()
            .background(GeometryReader { t in
                Color.clear.onAppear { textWidth = t.size.width }
                    .onChange(of: t.size.width) { _, w in textWidth = w }
            })
    }

    /// Pause at the start, glide to the end at 25 pt/s, pause, glide back.
    static func offset(_ overflow: CGFloat, _ t: TimeInterval) -> CGFloat {
        let pause = 2.0, glide = Double(overflow) / 25
        let phase = t.truncatingRemainder(dividingBy: 2 * (pause + glide))
        switch phase {
        case ..<pause: return 0
        case ..<(pause + glide): return overflow * CGFloat((phase - pause) / glide)
        case ..<(2 * pause + glide): return overflow
        default: return overflow * CGFloat(1 - (phase - 2 * pause - glide) / glide)
        }
    }
}

/// Contribution squares on a card, newest week on the right: as many weeks as fit, up to
/// about three months.
struct CardHeatmap: View {
    let days: [GitHub.Day]
    static let maxWeeks = 13

    var body: some View {
        Canvas { g, size in
            let rows = 7
            let gap = max(1, size.height / 26)
            let cell = (size.height - gap * CGFloat(rows - 1)) / CGFloat(rows), step = cell + gap
            let columns = min(Self.maxWeeks, Int((size.width + gap) / step))
            guard let last = days.last, columns > 0 else { return }
            // The last column ends on today (weeks start on Sunday).
            let total = (columns - 1) * rows + Heatmap.weekday(last.date) + 1
            let shown = Array(days.suffix(total)), start = total - shown.count
            let x0 = size.width - CGFloat(columns) * step + gap
            for (i, day) in shown.enumerated() {
                let k = i + start, today = i == shown.count - 1
                let rect = CGRect(x: x0 + CGFloat(k / rows) * step, y: CGFloat(k % rows) * step, width: cell, height: cell)
                Self.square(day, rect, today: today, in: g)
            }
        }
    }

    /// Today has a rim, and glows when there's something on it.
    static func square(_ day: GitHub.Day, _ rect: CGRect, today: Bool, in g: GraphicsContext) {
        let cell = rect.width, path = Path(roundedRect: rect, cornerRadius: cell * 0.25)
        var g = g
        if today {
            let rim = Path(roundedRect: rect.insetBy(dx: -0.5, dy: -0.5), cornerRadius: cell * 0.3)
            g.stroke(rim, with: .color(.white.opacity(0.55)), lineWidth: max(0.5, cell * 0.12))
            if day.level > 0 { g.addFilter(.shadow(color: Heatmap.color(4).opacity(0.9), radius: cell * 0.8)) }
        }
        g.fill(path, with: .color(Heatmap.color(day.level)))
    }
}
