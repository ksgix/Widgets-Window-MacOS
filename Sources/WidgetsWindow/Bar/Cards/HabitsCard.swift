// TickTick in the bar: how many of today's habits are done, and how many tasks are left. The mini
// window has the tasks, which can be ticked off, changed, added and deleted, and a week of each habit.
import AppKit
import SwiftUI

/// TickTick habits as a contribution graph: how many of your habits you did each day.
struct HabitsCard: View {
    @ObservedObject var model: Habits
    @ObservedObject var tasks: TickTickTasks
    let h: CGFloat

    var body: some View {
        if let e = model.error, model.habits.isEmpty {
            NoticeCard(symbol: "square.grid.3x3.square", text: e == "Connect TickTick" ? "TickTick" : e, h: h)
        } else {
            GraphCard(value: "\(model.doneCount)/\(model.habits.count)", label: "today", days: model.days, h: h) {
                // Tasks left today (red when some are overdue) take the streak's place: both don't fit.
                if !tasks.items.isEmpty {
                    Label("\(tasks.items.count)", systemImage: "checklist")
                        .foregroundStyle(tasks.items.contains(where: \.overdue) ? Color.red : CardStyle.secondary)
                } else if model.streak > 0 {
                    Label("\(model.streak)", systemImage: "flame.fill").foregroundStyle(CardStyle.green)
                }
            }
        }
    }
}

struct HabitRing: View {
    let progress: Double
    let color: Color
    let width: CGFloat
    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.22), lineWidth: width)
            Circle().trim(from: 0, to: min(1, progress)).stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if progress >= 1 {
                Image(systemName: "checkmark").font(.system(size: width * 1.6, weight: .heavy)).foregroundStyle(color)
            }
        }
    }
}

struct HabitsDetail: View {
    @ObservedObject var h: Habits
    @ObservedObject var tasks: TickTickTasks
    var body: some View {
        DetailCard(title: "TickTick", action: ("Open TickTick", { Apps.open("com.TickTick.task.mac") })) {
            if h.error == nil, tasks.loaded {
                TaskList(tasks: tasks)
                Divider().opacity(0.5)
                Text("Habits").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
            }
            if let e = h.error {
                Text(e == "Connect TickTick" ? "Connect TickTick in Settings → Accounts to see your habits." : e)
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            } else if h.habits.isEmpty {
                Text("No active habits.").font(.system(size: 12)).foregroundStyle(.secondary)
            } else {
                HStack(spacing: 18) {
                    stat("\(h.doneCount)/\(h.habits.count)", "today")
                    stat("\(h.streak)", h.streak == 1 ? "day streak" : "days streak")
                    stat("\(h.days.filter { $0.count > 0 }.count)", "active days")
                }
                ContributionGraph(days: h.days, key: "graphYear.habits")
            }
            let week = Habits.lastDays(7)
            ForEach(h.habits) { habit in
                HabitRow(h: h, habit: habit, week: week)
            }
            if let e = h.saveError {
                Text(e).font(.system(size: 11)).foregroundStyle(.orange).transition(.opacity)
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value).font(.system(size: 18, weight: .bold, design: .rounded))
            Text(label).font(.system(size: 10)).foregroundStyle(.secondary)
        }
    }
}

/// Today's and overdue tasks: click a circle to complete one, or a text to change it.
private struct TaskList: View {
    @ObservedObject var tasks: TickTickTasks
    /// The task being changed, or `new` for the box that adds one. One at a time, as there's one keyboard.
    @State private var box: String?
    private static let new = "new"
    private let shown = 6

    var body: some View {
        let items = tasks.items
        Text("Tasks").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
        if items.isEmpty {
            Label("All done", systemImage: "checkmark.circle.fill")
                .font(.system(size: 12)).foregroundStyle(.green)
        }
        ForEach(items.prefix(shown)) { task in
            row(task).transition(.opacity.combined(with: .move(edge: .leading)))
        }
        if items.count > shown {
            Text("+\(items.count - shown) more").font(.system(size: 11)).foregroundStyle(.secondary)
        }
        adder
        if let gone = tasks.deleted {
            HStack(spacing: 6) {
                Text("Deleted \u{201C}\(gone.title)\u{201D}").lineLimit(1).foregroundStyle(.secondary)
                Button("Undo") { tasks.undoDelete() }.buttonStyle(.plain).foregroundStyle(.blue)
            }
            .font(.system(size: 11))
            .transition(.opacity)
        }
        if let e = tasks.saveError {
            Text(e).font(.system(size: 11)).foregroundStyle(.orange).transition(.opacity)
        }
    }

    @ViewBuilder private func row(_ task: TickTickTask) -> some View {
        if box == task.id {
            TaskBox(symbol: "circle", prompt: task.title, text: task.title, priority: task.priority) { text, level, _ in
                tasks.change(task, title: text, priority: level)
                close()
            } close: { close() }
        } else {
            TaskRow(tasks: tasks, task: task) { box = task.id }
        }
    }

    @ViewBuilder private var adder: some View {
        if box == Self.new {
            // It stays open for the next one.
            TaskBox(symbol: "plus.circle", prompt: "New task in Inbox") { text, level, putBack in
                tasks.add(text, priority: level) { putBack($0, level) }
            } close: { close() }
        } else {
            Button { box = Self.new } label: {
                Label("Add a task", systemImage: "plus")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func close() {
        box = nil
        CardPopover.shared.endEditing()
    }
}

/// One task: the circle completes it, the text changes it; on hover a trash icon deletes it (with Undo).
private struct TaskRow: View {
    @ObservedObject var tasks: TickTickTasks
    let task: TickTickTask
    let change: () -> Void
    @State private var hover = false

    var body: some View {
        HStack(spacing: 10) {
            Button { tasks.complete(task) } label: {
                Image(systemName: "circle").font(.system(size: 15)).foregroundStyle(taskColor(task.priority))
            }
            .buttonStyle(.plain)
            .help("Complete")
            Button(action: change) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(task.title).font(.system(size: 13)).lineLimit(1)
                    if let when = when(task) {
                        Text(when).font(.system(size: 10)).foregroundStyle(task.overdue ? .red : .secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Change")
            Button { tasks.delete(task) } label: {
                Image(systemName: "trash").font(.system(size: 12)).foregroundStyle(.secondary)
                    .frame(width: 20, height: 20).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Delete")
            .opacity(hover ? 1 : 0)
            .disabled(!hover)
        }
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.12), value: hover)
    }

    /// "Overdue · 8 Dec", a time, or "Today"; nothing for an undated task.
    private func when(_ task: TickTickTask) -> String? {
        guard let due = task.due else { return nil }
        if task.overdue { return "Overdue · " + due.formatted(.dateTime.day().month(.abbreviated)) }
        return task.allDay ? "Today" : due.formatted(date: .omitted, time: .shortened)
    }
}

/// TickTick's priority colours: high red, medium orange, low blue, none grey.
private func taskColor(_ priority: Int) -> Color {
    switch priority {
    case 5...: return .red
    case 3..<5: return .orange
    case 1..<3: return .blue
    default: return .secondary
    }
}

/// One habit: click the row to check in today, or a square to check in that day.
private struct HabitRow: View {
    @ObservedObject var h: Habits
    let habit: Habits.Habit
    let week: [Date]
    @State private var hover = false

    private static let weekday: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEEE d MMM"
        return f
    }()

    var body: some View {
        HStack(spacing: 10) {
            Button { h.toggle(habit) } label: {
                HStack(spacing: 10) {
                    HabitRing(progress: habit.value / max(habit.goal, 0.001), color: habit.color, width: 3)
                        .frame(width: 20, height: 20)
                        .opacity(h.pending.contains("\(habit.id)@\(Habits.todayStamp)") ? 0.5 : 1)
                    Text(habit.name).font(.system(size: 13, weight: .medium)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        .strikethrough(habit.done, color: .secondary)
                        .foregroundStyle(habit.done ? .secondary : .primary)
                    Spacer(minLength: 8)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressScale())
            .help(habit.done ? "Undo today's check-in" : "Check in for today")

            // The last seven days, today on the right. Each square is a button.
            HStack(spacing: 3) {
                ForEach(week, id: \.self) { day in
                    DaySquare(done: h.isDone(habit, on: day), color: habit.color,
                              pending: h.pending.contains("\(habit.id)@\(Habits.stamp(day))"),
                              today: Calendar.current.isDateInToday(day)) { h.toggle(habit, on: day) }
                        .help("\(Self.weekday.string(from: day)): \(h.isDone(habit, on: day) ? "done (click to undo)" : "click to check in")")
                }
            }
        }
        .padding(.horizontal, 6).padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.white.opacity(hover ? 0.07 : 0)))
        .padding(.horizontal, -6)
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.12), value: hover)
    }
}

private struct DaySquare: View {
    let done: Bool
    let color: Color
    let pending: Bool
    let today: Bool
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(done ? color : Color.white.opacity(hover ? 0.22 : 0.1))
                .overlay(RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .strokeBorder(Color.white.opacity(today ? 0.45 : (hover ? 0.3 : 0)), lineWidth: 1))
                .frame(width: 13, height: 13)
                .opacity(pending ? 0.5 : 1)
                .scaleEffect(hover ? 1.15 : 1)
                .contentShape(Rectangle().inset(by: -1.5))
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: hover)
    }
}

/// A task's text with flags for TickTick's high, medium and low importance. While it's there the
/// mini window takes the keyboard. Return is `done`, Esc is `close`.
private struct TaskBox: View {
    let symbol: String
    let prompt: String
    @State var text = ""
    /// TickTick's 5 high, 3 medium, 1 low, or 0 none.
    @State var priority = 0
    /// With a way to put a text back that couldn't be saved.
    let done: (_ text: String, _ priority: Int, _ putBack: @escaping (String, Int) -> Void) -> Void
    let close: () -> Void
    @FocusState private var focused: Bool

    init(symbol: String, prompt: String, text: String = "", priority: Int = 0,
         done: @escaping (_ text: String, _ priority: Int, _ putBack: @escaping (String, Int) -> Void) -> Void, close: @escaping () -> Void) {
        self.symbol = symbol
        self.prompt = prompt
        _text = State(initialValue: text)
        _priority = State(initialValue: priority)
        self.done = done
        self.close = close
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 15)).foregroundStyle(taskColor(priority))
            TextField(prompt, text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($focused)
                .onSubmit(submit)
                .onExitCommand(perform: close)
            HStack(spacing: 2) {
                flag(5, "High")
                flag(3, "Medium")
                flag(1, "Low")
            }
        }
        .onAppear {
            CardPopover.shared.beginEditing()
            DispatchQueue.main.async { focused = true }
        }
    }

    private func flag(_ level: Int, _ name: String) -> some View {
        let on = priority == level
        return Button {
            priority = on ? 0 : level
            focused = true
        } label: {
            Image(systemName: on ? "flag.fill" : "flag")
                .font(.system(size: 11))
                .foregroundStyle(taskColor(level))
                .opacity(priority == 0 || on ? 1 : 0.4)
                .frame(width: 20, height: 20)
                .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.white.opacity(on ? 0.12 : 0)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(on ? "\(name) importance (click to clear)" : "\(name) importance")
    }

    private func submit() {
        let said = text, level = priority
        guard !said.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        text = ""
        priority = 0
        focused = true
        done(said, level) { back, level in
            if text.isEmpty { text = back; priority = level }
        }
    }
}
