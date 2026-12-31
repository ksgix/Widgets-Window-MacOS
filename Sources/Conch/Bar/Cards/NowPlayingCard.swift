// What Spotify plays, in the bar. A small meter shows the volume when you change it.
import AppKit
import SwiftUI

/// Album art at full height, title and artist over a thin progress line, and play/pause.
/// The card glows with the cover's colour, and little bars bounce while it plays.
struct NowPlayingCard: View {
    @ObservedObject var np: NowPlaying
    let h: CGFloat
    @ObservedObject private var volume = SystemVolume.shared
    /// True for a moment after the volume changes: the progress bar becomes a level meter.
    @State private var showVolume = false
    @State private var hideVolume: DispatchWorkItem?

    var body: some View {
        HStack(spacing: h * 0.18) {
            art
            VStack(alignment: .leading, spacing: 1) {
                let title = np.title.isEmpty ? (np.error ?? (np.running ? "Not Playing" : "Spotify")) : np.title
                Marquee(text: title, font: .system(size: CardStyle.text(h, 0.25, min: 10), weight: .semibold), color: .white).id(title)
                HStack(spacing: 4) {
                    if np.running && !np.title.isEmpty {
                        EqualizerBars(playing: np.playing, color: NSColor(np.tint ?? CardStyle.green))
                            .frame(width: 9, height: 8)
                    }
                    Marquee(text: np.artist.isEmpty ? (np.running ? "Spotify" : "Press play") : np.artist,
                            font: .system(size: CardStyle.text(h, 0.21, min: 9), weight: .medium), color: CardStyle.secondary).id(np.artist)
                }
                GeometryReader { g in
                    Capsule().fill(Color.white.opacity(0.15))
                        .overlay(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.85)).frame(width: max(0, g.size.width * np.progress))
                        }
                }
                .frame(height: 2.5)
                .opacity(showVolume ? 0 : 1)
                .overlay(alignment: .leading) {
                    if showVolume { volumeMeter.transition(.opacity.combined(with: .scale(scale: 0.6, anchor: .leading))) }
                }
                .padding(.top, 2)
            }
            playButton
        }
        .padding(.trailing, h * 0.16)
        .background(alignment: .leading) {
            // The cover's colour spills into the card, and glows brighter while the volume moves.
            let tint = np.tint ?? (showVolume ? .white : .clear)
            LinearGradient(colors: [tint.opacity(showVolume ? 0.75 : 0.5), tint.opacity(showVolume ? 0.3 : 0.12), .clear],
                           startPoint: .leading, endPoint: .trailing)
                .animation(.easeInOut(duration: 0.8), value: np.tint)
        }
        .onChange(of: volume.changes) { volumeChanged() }
    }

    /// A speaker and a bar that fills to the new volume, in the cover's colour.
    private var volumeMeter: some View {
        let level = volume.muted ? 0 : CGFloat(volume.level)
        let symbol = level == 0 ? "speaker.slash.fill"
            : level < 0.34 ? "speaker.wave.1.fill" : level < 0.67 ? "speaker.wave.2.fill" : "speaker.wave.3.fill"
        let color = np.tint.map { Color(nsColor: NSColor($0).blended(withFraction: 0.35, of: .white) ?? .white) } ?? .white
        return HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: CardStyle.text(h, 0.17, min: 8), weight: .bold))
                .foregroundStyle(.white)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: CardStyle.text(h, 0.26, min: 12), alignment: .leading)
            GeometryReader { g in
                Capsule().fill(Color.white.opacity(0.18))
                    .overlay(alignment: .leading) {
                        Capsule().fill(color)
                            .frame(width: max(4, g.size.width * level))
                            .shadow(color: color.opacity(0.9), radius: 4)
                    }
            }
            .frame(height: 4)
        }
        .frame(height: 10)
        .animation(.spring(response: 0.28, dampingFraction: 0.72), value: level)
    }

    private func volumeChanged() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { showVolume = true }
        hideVolume?.cancel()
        let work = DispatchWorkItem { withAnimation(.easeOut(duration: 0.4)) { showVolume = false } }
        hideVolume = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6, execute: work)
    }

    private var art: some View {
        ZStack {
            SpotifyArt.gradient
            if let image = np.artwork {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
                    .transition(.opacity)
            } else {
                Image(systemName: "music.note").font(.system(size: h * 0.4, weight: .bold)).foregroundStyle(.white)
            }
        }
        .frame(width: h, height: h)
        .clipped()
        .animation(.easeInOut(duration: 0.4), value: np.artwork)
    }

    private var playButton: some View {
        let d = (h * 0.6).rounded()
        return Button { np.playPause() } label: {
            Image(systemName: np.playing ? "pause.fill" : "play.fill")
                .font(.system(size: d * 0.42, weight: .bold))
                .foregroundStyle(.black)
                .frame(width: d, height: d)
                .background(Circle().fill(Color.white))
                .shadow(color: (np.tint ?? .white).opacity(np.playing ? 0.7 : 0), radius: 6)
                .contentShape(Circle())
        }
        .buttonStyle(PressScale())
        .animation(.easeInOut(duration: 0.3), value: np.playing)
    }
}

struct NowPlayingDetail: View {
    @ObservedObject var np: NowPlaying
    var body: some View {
        DetailCard(title: "Now Playing · Spotify", action: ("Open Spotify", { Apps.open(Spotify.bundleID) })) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(SpotifyArt.gradient)
                    if let image = np.artwork {
                        Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "music.note").font(.system(size: 34, weight: .bold)).foregroundStyle(.white)
                    }
                }
                .frame(width: 92, height: 92)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .shadow(radius: 6, y: 3)

                VStack(alignment: .leading, spacing: 3) {
                    Marquee(text: np.title.isEmpty ? (np.error ?? (np.running ? "Nothing playing" : "Spotify isn't open")) : np.title,
                            font: .system(size: 15, weight: .semibold), color: .primary).id(np.title)
                    if !np.artist.isEmpty {
                        Marquee(text: np.artist, font: .system(size: 13), color: .secondary).id(np.artist)
                    }
                    Spacer(minLength: 6)
                    if np.duration > 0 {
                        ProgressView(value: np.progress).tint(.white)
                        HStack {
                            Text(Self.time(np.position)); Spacer(); Text("-" + Self.time(np.duration - np.position))
                        }
                        .font(.system(size: 10).monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
            }
            HStack(spacing: 34) {
                Spacer()
                button("backward.fill", 18) { np.send("previous track") }
                button(np.playing ? "pause.fill" : "play.fill", 26) { np.playPause() }
                button("forward.fill", 18) { np.send("next track") }
                Spacer()
            }
        }
    }

    private func button(_ symbol: String, _ size: CGFloat, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: size)).frame(width: 36, height: 30).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    static func time(_ t: Double) -> String {
        let t = max(0, Int(t))
        return String(format: "%d:%02d", t / 60, t % 60)
    }
}
