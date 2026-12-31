// Reminders in the bar: today's date and what's due. The mini window has a month to look ahead.
import AppKit
import SwiftUI

/// Today's date, like the Calendar icon, beside what's due.
struct RemindersCard: View {
    @ObservedObject var r: RemindersStore
    let h: CGFloat

    var body: some View {
        let due = r.due(on: Date(), isToday: true)
        HStack(spacing: h * 0.16) {
            TimelineView(.everyMinute) { ctx in
                VStack(spacing: -h * 0.04) {
                    Text(ctx.date.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                        .font(.system(size: CardStyle.text(h, 0.18, min: 8), weight: .bold)).foregroundStyle(Color(red: 1, green: 0.3, blue: 0.27))
                    Text(ctx.date.formatted(.dateTime.day()))
                        .font(.system(size: h * 0.46, weight: .light)).monospacedDigit().foregroundStyle(.white)
                }
                .fixedSize()
            }
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text("\(due.count)").font(.system(size: CardStyle.text(h, 0.3, min: 11), weight: .semibold)).monospacedDigit()
                        .foregroundStyle(due.contains(where: \.overdue) ? Color.red : .white)
                    Text("to do").font(.system(size: CardStyle.text(h, 0.2, min: 8.5), weight: .medium)).foregroundStyle(CardStyle.secondary)
                }
                Group {
                    if let e = r.error {
                        Text(e).foregroundStyle(CardStyle.secondary)
                    } else if let item = due.first {
                        HStack(spacing: 4) {
                            Button { r.complete(item) } label: {
                                Circle().strokeBorder(item.color, lineWidth: 1.2).frame(width: 9, height: 9).contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            Text(item.title).foregroundStyle(.white.opacity(0.9))
                        }
                    } else {
                        Label("All done", systemImage: "checkmark.circle.fill").foregroundStyle(CardStyle.green)
                    }
                }
                .font(.system(size: CardStyle.text(h, 0.22, min: 9), weight: .medium))
                .lineLimit(1)
            }
        }
        .padding(.horizontal, h * 0.16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The mini window: a month calendar with a dot on days that have reminders, and the
/// reminders for the chosen day below it (today includes anything overdue).
struct RemindersDetail: View {
    @ObservedObject var r: RemindersStore
    @State private var month = Calendar.current.dateInterval(of: .month, for: Date())!.start
    @State private var selected = Calendar.current.startOfDay(for: Date())

    var body: some View {
        let cal = Calendar.current
        let isToday = cal.isDateInToday(selected)
        let list = r.due(on: selected, isToday: isToday)
        DetailCard(title: Date().formatted(.dateTime.weekday(.wide).month(.wide).day()),
                   action: ("Open Reminders", { Apps.open("com.apple.reminders") })) {
            MonthView(month: $month, selected: $selected, marks: marks)
                .frame(width: 236)
            Divider().opacity(0.5)
            Text(isToday ? "Today" : selected.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                .font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
            if let e = r.error {
                Text(e == "Allow Reminders access" ? "Allow Reminders access in System Settings → Privacy & Security → Reminders." : e)
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            } else if list.isEmpty {
                Label(isToday ? "Nothing due today" : "Nothing due", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 12)).foregroundStyle(isToday ? .green : .secondary)
            }
            ForEach(list.prefix(6)) { item in
                HStack(spacing: 10) {
                    Button { r.complete(item) } label: {
                        Image(systemName: "circle").font(.system(size: 15)).foregroundStyle(item.color)
                    }
                    .buttonStyle(.plain)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.title).font(.system(size: 13)).lineLimit(1)
                        if let due = item.due {
                            Text(item.overdue ? "Overdue · \(due.formatted(date: .abbreviated, time: .omitted))"
                                              : item.timed ? due.formatted(date: .omitted, time: .shortened) : "All day")
                                .font(.system(size: 10)).foregroundStyle(item.overdue ? .red : .secondary)
                        }
                    }
                }
            }
            if list.count > 6 {
                Text("+\(list.count - 6) more").font(.system(size: 11)).foregroundStyle(.secondary)
            }
        }
    }

    /// The colour of the first reminder of each day.
    private var marks: [Date: Color] {
        var out: [Date: Color] = [:]
        for item in r.items { if let due = item.due { let day = Calendar.current.startOfDay(for: due); if out[day] == nil { out[day] = item.color } } }
        return out
    }
}

/// A month grid: today in red, the selected day ringed, and a dot under days that have
/// something on them. Arrows change the month; the middle dot jumps back to today.
struct MonthView: View {
    @Binding var month: Date
    @Binding var selected: Date
    /// Start of day → dot colour.
    var marks: [Date: Color] = [:]

    var body: some View {
        let cal = Calendar.current
        let days = cal.range(of: .day, in: .month, for: month)!.count
        let leading = (cal.component(.weekday, from: month) - cal.firstWeekday + 7) % 7
        let symbols = Array(cal.veryShortWeekdaySymbols[(cal.firstWeekday - 1)...] + cal.veryShortWeekdaySymbols[..<(cal.firstWeekday - 1)])
        let cells: [Int?] = Array(repeating: nil, count: leading) + (1...days).map { Optional($0) }

        VStack(spacing: 6) {
            HStack {
                Text(month, format: .dateTime.month(.wide).year()).font(.system(size: 13, weight: .semibold))
                Spacer()
                Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                Button {
                    month = cal.dateInterval(of: .month, for: Date())!.start
                    selected = cal.startOfDay(for: Date())
                } label: { Image(systemName: "circle.fill").font(.system(size: 6)) }
                Button { shift(1) } label: { Image(systemName: "chevron.right") }
            }
            .buttonStyle(.borderless)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 2) {
                ForEach(symbols.indices, id: \.self) { Text(symbols[$0]).font(.caption2).foregroundStyle(.secondary) }
                ForEach(cells.indices, id: \.self) { i in
                    if let d = cells[i] {
                        let date = cal.date(byAdding: .day, value: d - 1, to: month)!
                        day(d, date)
                    } else {
                        Color.clear.frame(width: 26, height: 28)
                    }
                }
            }
        }
    }

    private func day(_ d: Int, _ date: Date) -> some View {
        let cal = Calendar.current
        let today = cal.isDateInToday(date)
        let isSelected = cal.isDate(date, inSameDayAs: selected)
        return Button { selected = date } label: {
            VStack(spacing: 1) {
                Text("\(d)")
                    .font(.system(size: 12, weight: today ? .semibold : .regular)).monospacedDigit()
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(today ? Color.red : .clear))
                    .overlay(Circle().strokeBorder(Color.white.opacity(isSelected && !today ? 0.6 : 0), lineWidth: 1))
                    .foregroundStyle(today ? .white : .primary)
                Circle().fill(marks[date] ?? .clear).frame(width: 4, height: 4)
            }
            .frame(width: 26, height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func shift(_ n: Int) {
        month = Calendar.current.date(byAdding: .month, value: n, to: month)!
    }
}
