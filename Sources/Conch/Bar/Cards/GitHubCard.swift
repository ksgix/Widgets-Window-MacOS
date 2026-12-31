// GitHub in the bar: today's contributions, your streak and three months of squares. The mini window
// can show the whole year.
import AppKit
import SwiftUI

/// A big number with a short label, beside a contribution graph.
struct GraphCard<Badge: View>: View {
    let value: String
    let label: String
    var valueColor: Color = .white
    let days: [GitHub.Day]
    let h: CGFloat
    @ViewBuilder var badge: Badge

    var body: some View {
        HStack(spacing: h * 0.14) {
            VStack(alignment: .leading, spacing: 0) {
                Text(value).font(.system(size: h * 0.4, weight: .semibold)).monospacedDigit().foregroundStyle(valueColor)
                    .minimumScaleFactor(0.6)
                HStack(spacing: 3) {
                    Text(label).foregroundStyle(CardStyle.secondary)
                    badge
                }
                .font(.system(size: CardStyle.text(h, 0.2, min: 8.5), weight: .medium))
            }
            .lineLimit(1)
            .fixedSize()
            CardHeatmap(days: days)
        }
        .padding(.horizontal, h * 0.16)
        .padding(.vertical, h * 0.14)
    }
}

struct GitHubCard: View {
    @ObservedObject var gh: GitHub
    let h: CGFloat

    var body: some View {
        if let e = gh.error, gh.days.isEmpty {
            NoticeCard(symbol: "square.grid.3x3.fill", text: e, h: h)
        } else {
            GraphCard(value: "\(gh.today)", label: "today", days: gh.days, h: h) {
                if let n = gh.notifications, n > 0 {
                    Label("\(n)", systemImage: "bell.fill").labelStyle(.titleAndIcon).foregroundStyle(.orange)
                } else if gh.streak > 0 {
                    Label("\(gh.streak)", systemImage: "flame.fill").foregroundStyle(CardStyle.green)
                }
            }
        }
    }
}

/// A card that has nothing to show yet: an icon and a word or two.
struct NoticeCard: View {
    let symbol: String
    let text: String
    let h: CGFloat
    var body: some View {
        Label(text, systemImage: symbol)
            .font(.system(size: CardStyle.text(h, 0.24, min: 10), weight: .semibold))
            .foregroundStyle(CardStyle.secondary)
            .lineLimit(2)
            .padding(.horizontal, h * 0.16)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct GitHubDetail: View {
    @ObservedObject var gh: GitHub
    var body: some View {
        DetailCard(title: gh.login.isEmpty ? "GitHub" : "GitHub · \(gh.login)",
                   action: ("Open GitHub", { Apps.open(url: gh.notifications != nil ? "https://github.com/notifications" : "https://github.com/\(gh.login)") })) {
            if let e = gh.error {
                Text(e == "Add your GitHub username" ? "Add your GitHub username or a token in Settings → Accounts." : e)
                    .fixedSize(horizontal: false, vertical: true)
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            }
            HStack(spacing: 18) {
                stat("\(gh.today)", "today")
                stat("\(gh.streak)", gh.streak == 1 ? "day streak" : "days streak")
                stat("\(gh.total)", "past year")
                if let n = gh.notifications { stat("\(n)", "unread") }
            }
            ContributionGraph(days: gh.days, key: "graphYear.github")
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value).font(.system(size: 18, weight: .bold, design: .rounded))
            Text(label).font(.system(size: 10)).foregroundStyle(.secondary)
        }
    }
}

/// The graph in a mini window: the last three months, or the past year when expanded
/// (two rows of half a year, so the squares stay big enough to read). The choice is kept.
struct ContributionGraph: View {
    let days: [GitHub.Day]
    @AppStorage private var year: Bool
    /// The mini window's content width (DetailCard is 300 pt with 16 pt padding).
    private let width: CGFloat = 268

    init(days: [GitHub.Day], key: String) {
        self.days = days
        _year = AppStorage(wrappedValue: false, key)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(year ? "Past year" : "Last 3 months")
                    .font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                Spacer()
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { year.toggle() }
                } label: {
                    HStack(spacing: 3) {
                        Text(year ? "Show 3 months" : "Show year")
                        Image(systemName: year ? "chevron.up" : "chevron.down").font(.system(size: 9, weight: .bold))
                    }
                }
                .buttonStyle(.link).font(.system(size: 11))
            }
            if year {
                let weeks = Self.columns(days, count: 54)
                grid(Array(weeks[..<27]), gap: 2)
                grid(Array(weeks[27...]), gap: 2)
            } else {
                grid(Self.columns(days, count: CardHeatmap.maxWeeks), gap: 3)
            }
        }
    }

    private static let labelHeight: CGFloat = 13

    private func grid(_ columns: [[GitHub.Day?]], gap: CGFloat) -> some View {
        let n = CGFloat(max(1, columns.count))
        let cell = ((width - gap * (n - 1)) / n).rounded(.down)
        let today = days.last?.date
        return Canvas { g, _ in
            var lastLabelX = -CGFloat.infinity
            var lastMonth = ""
            for (c, column) in columns.enumerated() {
                let x = CGFloat(c) * (cell + gap)
                // Month name over the first week of each month.
                if let first = column.first(where: { $0 != nil }) ?? nil {
                    let month = String(first.date.dropFirst(5).prefix(2))
                    if month != lastMonth {
                        if !lastMonth.isEmpty || c == 0, x - lastLabelX >= 26, x + 20 <= width, let name = Self.monthName(month) {
                            g.draw(Text(name).font(.system(size: 9, weight: .medium)).foregroundColor(.secondary),
                                   at: CGPoint(x: x, y: 0), anchor: .topLeading)
                            lastLabelX = x
                        }
                        lastMonth = month
                    }
                }
                for (r, day) in column.enumerated() {
                    guard let day else { continue }
                    let rect = CGRect(x: x, y: Self.labelHeight + CGFloat(r) * (cell + gap), width: cell, height: cell)
                    CardHeatmap.square(day, rect, today: day.date == today, in: g)
                }
            }
        }
        .frame(width: width, height: Self.labelHeight + cell * 7 + gap * 6)
    }

    /// The last `count` weeks as columns of seven days (Sunday first), ending with today's
    /// week; days before the data starts or after today are nil.
    static func columns(_ days: [GitHub.Day], count: Int) -> [[GitHub.Day?]] {
        var out = Array(repeating: [GitHub.Day?](repeating: nil, count: 7), count: count)
        guard let last = days.last else { return out }
        let total = (count - 1) * 7 + Heatmap.weekday(last.date) + 1
        let shown = days.suffix(total)
        let start = total - shown.count
        for (i, day) in shown.enumerated() { out[(i + start) / 7][(i + start) % 7] = day }
        return out
    }

    private static func monthName(_ mm: String) -> String? {
        guard let m = Int(mm), (1...12).contains(m) else { return nil }
        return DateFormatter().shortMonthSymbols[m - 1]
    }
}
