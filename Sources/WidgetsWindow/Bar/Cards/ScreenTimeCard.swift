// Screen time and the battery in the bar: a ring that fills up to your daily goal, and what's left.
import AppKit
import IOKit
import SwiftUI

/// A number in a progress ring.
struct RingCard: View {
    let progress: Double
    let value: String
    let color: Color
    let h: CGFloat

    var body: some View {
        let line = max(2.5, h * 0.08)
        ZStack {
            Circle().stroke(Color.white.opacity(0.1), lineWidth: line)
            Circle().trim(from: 0, to: min(1, progress))
                .stroke(AngularGradient(colors: [color.opacity(0.55), color], center: .center,
                                        startAngle: .degrees(0), endAngle: .degrees(360 * max(0.05, min(1, progress)))),
                        style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: color.opacity(0.65), radius: line * 0.9)
                .opacity(progress > 0.005 ? 1 : 0)   // no lone dot at zero
                .animation(.easeOut(duration: 0.6), value: progress)
            Text(value).font(.system(size: CardStyle.text(h, 0.24, min: 9), weight: .semibold)).monospacedDigit()
                .foregroundStyle(.white).minimumScaleFactor(0.6).lineLimit(1)
                .padding(.horizontal, line * 1.4)
        }
        .padding(h * 0.12)
    }
}

struct ScreenTimeCard: View {
    @ObservedObject var st: ScreenTime
    @ObservedObject private var store = ConfigStore.shared
    let h: CGFloat
    var body: some View {
        let goal = max(0.25, store.config.screenTimeGoalHours) * 3600
        let total = st.total
        let value = total < 3600 ? "\(total / 60)m" : String(format: "%.1fh", Double(total) / 3600)
        HStack(spacing: 0) {
            RingCard(progress: Double(total) / goal, value: value,
                     color: Double(total) > goal ? .orange : Color(red: 0.25, green: 0.6, blue: 1), h: h)
                .frame(width: h)
            BatteryPart(battery: battery, h: h)
            Spacer(minLength: 0)
        }
        .background(alignment: .trailing) {
            // Low battery: the battery half glows orange (red at 10%) and the card is outlined.
            if battery.low {
                LinearGradient(colors: [.clear, battery.color.opacity(0.28)], startPoint: .leading, endPoint: .trailing)
                    .transition(.opacity)
            }
        }
        .overlay {
            if battery.low {
                RoundedRectangle(cornerRadius: CardStyle.radius(h), style: .continuous)
                    .strokeBorder(battery.color.opacity(0.85), lineWidth: 1.5)
                    .shadow(color: battery.color.opacity(0.6), radius: 4)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.5), value: battery.low)
        .animation(.easeInOut(duration: 0.5), value: battery.critical)
    }
    @ObservedObject private var battery = Demo.isOn ? Battery.sample : Battery.shared
}

/// The battery half of the Screen Time card: level, a battery that fills, and what's next.
private struct BatteryPart: View {
    @ObservedObject var battery: Battery
    let h: CGFloat
    var body: some View {
        VStack(alignment: .leading, spacing: h * 0.04) {
            if battery.present {
                HStack(spacing: h * 0.05) {
                    Text(battery.percentText)
                        .font(.system(size: CardStyle.text(h, 0.27, min: 10), weight: .semibold)).monospacedDigit()
                        .foregroundStyle(battery.low ? battery.color : .white)
                        .contentTransition(.numericText(value: battery.level))
                        .animation(.easeOut(duration: 0.4), value: battery.level)
                    if battery.low {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.system(size: CardStyle.text(h, 0.2, min: 9), weight: .bold))
                            .foregroundStyle(battery.color)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                BatteryGlyph(level: battery.level, color: battery.color, plugged: battery.pluggedIn)
                    .frame(width: h * 0.62, height: h * 0.25)
                Text(battery.full ? "Charged" : battery.charging ? (battery.minutesLeft.map { Battery.minutes($0) + " to full" } ?? "Charging")
                     : battery.minutesLeft.map { Battery.minutes($0) + " left" } ?? (battery.pluggedIn ? "Plugged in" : "On battery"))
                    .font(.system(size: CardStyle.text(h, 0.17, min: 8), weight: .medium))
                    .foregroundStyle(CardStyle.secondary).lineLimit(1).minimumScaleFactor(0.7)
            } else {
                Image(systemName: "powerplug.fill").font(.system(size: h * 0.3)).foregroundStyle(CardStyle.secondary)
                Text("Power adapter").font(.system(size: CardStyle.text(h, 0.17, min: 8))).foregroundStyle(CardStyle.secondary)
            }
        }
        .padding(.leading, h * 0.02)
        .padding(.trailing, h * 0.14)
    }
}

extension ScreenTime {
    static let palette: [Color] = [.blue, .purple, .pink, .orange, .teal, .gray]

    /// The top five apps' seconds, then everything else in one part.
    static func parts(_ top: [(id: String, seconds: Int)]) -> [Int] {
        let head = top.prefix(5).map(\.seconds)
        let rest = top.dropFirst(5).reduce(0) { $0 + $1.seconds }
        return rest > 0 ? head + [rest] : head
    }
}

/// One bar split into the top apps' shares.
struct UsageBar: View {
    let parts: [Int]
    var body: some View {
        GeometryReader { g in
            let total = max(1, parts.reduce(0, +))
            HStack(spacing: 1) {
                ForEach(Array(parts.enumerated()), id: \.offset) { i, v in
                    Rectangle().fill(ScreenTime.palette[min(i, ScreenTime.palette.count - 1)])
                        .frame(width: max(1, g.size.width * CGFloat(v) / CGFloat(total) - 1))
                }
            }
            .clipShape(Capsule())
        }
    }
}

struct ScreenTimeDetail: View {
    @ObservedObject var st: ScreenTime
    var body: some View {
        let top = st.top
        DetailCard(title: "Battery") {
            BatterySection(battery: Demo.isOn ? .sample : .shared)
            Divider().opacity(0.5)
            Text("Screen Time · Today").font(.system(size: 13, weight: .bold)).foregroundStyle(.secondary)
            Text(st.total.durationText).font(.system(size: 30, weight: .bold, design: .rounded))
            UsageBar(parts: ScreenTime.parts(top)).frame(height: 7)
            VStack(spacing: 7) {
                ForEach(Array(top.prefix(6).enumerated()), id: \.offset) { i, app in
                    HStack(spacing: 8) {
                        Circle().fill(ScreenTime.palette[min(i, 5)]).frame(width: 7, height: 7)
                        if let icon = Apps.icon(app.id) { Image(nsImage: icon).resizable().frame(width: 18, height: 18) }
                        Text(Apps.name(app.id)).font(.system(size: 12)).lineLimit(1)
                        Spacer()
                        Text(app.seconds.durationText).font(.system(size: 12).monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
            }
            Text("Counted by Widgets Window, because macOS doesn't share its own Screen Time.")
                .font(.system(size: 10)).foregroundStyle(.tertiary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Level, what's next, and the battery's condition, in the Screen Time mini window.
private struct BatterySection: View {
    @ObservedObject var battery: Battery
    @State private var health = Battery.health()

    var body: some View {
        if battery.present {
            HStack(spacing: 14) {
                BatteryGlyph(level: battery.level, color: battery.color, plugged: battery.pluggedIn)
                    .frame(width: 70, height: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text(battery.percentText).font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit()
                        .contentTransition(.numericText(value: battery.level))
                    Text(battery.statusText).font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }
            if battery.low {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(battery.color)
                    Text(battery.lowPowerMode ? "Low battery. Plug in soon." : "Low battery. Plug in, or turn on Low Power Mode.")
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 10).padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(battery.color.opacity(0.18)))
            }
            VStack(spacing: 6) {
                row("Power source", battery.pluggedIn ? "Power adapter" : "Battery")
                if let p = health.percent { row("Maximum capacity", "\(p)%") }
                if let c = health.cycles { row("Cycle count", "\(c)") }
                row("Low Power Mode", battery.lowPowerMode ? "On" : "Off")
            }
        } else {
            Text("This Mac runs on a power adapter.").font(.system(size: 12)).foregroundStyle(.secondary)
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).monospacedDigit()
        }
        .font(.system(size: 12))
    }
}

extension Battery {
    /// Battery wear and cycles, from the registry (cheap, read on demand).
    struct Health {
        var percent: Int?
        var cycles: Int?
    }

    static func health() -> Health {
        if Demo.isOn { return Health(percent: 96, cycles: 112) }
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return Health() }
        defer { IOObjectRelease(service) }
        func prop(_ key: String) -> Any? {
            IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
        }
        var h = Health()
        h.cycles = prop("CycleCount") as? Int
        // Apple silicon keeps the mAh figures inside BatteryData; Intel Macs at the top level.
        let data = prop("BatteryData") as? [String: Any] ?? [:]
        let fullCharge = (prop("AppleRawMaxCapacity") as? Int) ?? (data["FullChargeCapacity"] as? Int) ?? (data["AppleRawMaxCapacity"] as? Int)
        let design = (prop("DesignCapacity") as? Int) ?? (data["DesignCapacity"] as? Int)
        if let fullCharge, let design, design > 0 {
            h.percent = min(100, Int((Double(fullCharge) / Double(design) * 100).rounded()))
        }
        return h
    }
}

/// A battery outline filled to the level, with a bolt while plugged in.
struct BatteryGlyph: View {
    let level: Double
    let color: Color
    let plugged: Bool

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let nub = w * 0.07
            let body = w - nub - 1
            let line = max(1, h * 0.09)
            let inset = line + max(1, h * 0.07)
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: h * 0.3, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.4), lineWidth: line)
                    .frame(width: body)
                RoundedRectangle(cornerRadius: h * 0.18, style: .continuous)
                    .fill(color)
                    .frame(width: max(h * 0.2, (body - inset * 2) * min(1, max(0, level))), height: h - inset * 2)
                    .offset(x: inset)
                    .shadow(color: color.opacity(plugged ? 0.7 : 0), radius: 3)
                    .animation(.spring(response: 0.6, dampingFraction: 0.85), value: level)
                UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 0, bottomTrailingRadius: nub, topTrailingRadius: nub)
                    .fill(Color.white.opacity(0.4))
                    .frame(width: nub, height: h * 0.36)
                    .offset(x: body + 1)
                if plugged {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: h * 0.62, weight: .black))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.6), radius: 1.5)
                        .frame(width: body)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .frame(width: w, height: h, alignment: .leading)
            .animation(.spring(response: 0.35, dampingFraction: 0.6), value: plugged)
        }
    }
}
