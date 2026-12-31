// The cards in the bar: big numbers, quiet grey labels, rounded dark tiles. Each has a mini window
// (its *Detail view) that opens on hover or click. They show the same data as the widgets.
import AppKit
import SwiftUI

/// Keeps awake what the cards in the bar show, and nothing else.
@MainActor
enum Cards {
    static func settle() {
        let on = BarState.shared.isOn, bar = BarStore.shared.config
        var needed: [Source] = on ? bar.cards.filter(\.enabled).flatMap { sources($0.kind) } : []
        if on, bar.showTrash, !Demo.isOn { needed.append(Trash.shared) }
        Stores.shared.keep(needed)
        Stores.shared.settle()
    }

    private static func sources(_ kind: CardKind) -> [Source] {
        let s = Stores.shared
        switch kind {
        case .weather: return [s.weather]
        case .folder: return []
        case .habits: return [s.habitsSource, s.tasksSource]
        case .nowplaying: return [s.musicSource]
        case .github: return [s.githubSource]
        case .reminders: return [s.remindersSource]
        case .screentime: return [s.batterySource]   // screen time counts by itself: see `Stores.settle`
        }
    }

    /// Reads a card's data again now.
    static func refresh(_ kind: CardKind) { sources(kind).forEach { $0.reload() } }
}

/// The card face for a kind, at card height h.
struct CardFace: View {
    let kind: CardKind
    let h: CGFloat
    private var cards: Stores { .shared }

    var body: some View {
        Group {
            switch kind {
            case .weather: WeatherCard(w: cards.weather, h: h)
            case .folder: FolderCard(h: h)
            case .habits: HabitsCard(model: cards.habits, tasks: cards.tasks, h: h)
            case .nowplaying: NowPlayingCard(np: cards.nowPlaying, h: h)
            case .github: GitHubCard(gh: cards.github, h: h)
            case .reminders: RemindersCard(r: cards.reminders, h: h)
            case .screentime: ScreenTimeCard(st: cards.screenTime, h: h)
            }
        }
        .frame(width: (h * kind.aspect).rounded(), height: h)
        .background(CardBackground(h: h))
        .clipShape(RoundedRectangle(cornerRadius: CardStyle.radius(h), style: .continuous))
        .environment(\.colorScheme, .dark)
    }
}

/// The mini window for a kind.
struct CardDetail: View {
    let kind: CardKind
    private var cards: Stores { .shared }

    var body: some View {
        switch kind {
        case .weather: WeatherDetail(w: cards.weather)
        case .folder: FolderDetail()
        case .habits: HabitsDetail(h: cards.habits, tasks: cards.tasks)
        case .nowplaying: NowPlayingDetail(np: cards.nowPlaying)
        case .github: GitHubDetail(gh: cards.github)
        case .reminders: RemindersDetail(r: cards.reminders)
        case .screentime: ScreenTimeDetail(st: cards.screenTime)
        }
    }
}
