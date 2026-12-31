// The weather in the bar: today's temperature over a live sky and the next three days. The whole
// forecast is in the mini window.
import AppKit
import SwiftUI

/// Today's temperature over the live sky, then the next three days.
struct WeatherCard: View {
    @ObservedObject var w: Weather
    let h: CGFloat

    var body: some View {
        HStack(spacing: 0) {
            today.frame(width: (h * 1.1).rounded())
            HStack(spacing: 0) {
                ForEach(w.days.dropFirst().prefix(3)) { d in
                    VStack(spacing: 0) {
                        Text(d.date.formatted(.dateTime.weekday(.abbreviated)))
                            .font(.system(size: CardStyle.text(h, 0.2, min: 8.5), weight: .medium)).foregroundStyle(CardStyle.secondary)
                        Image(systemName: d.sky.symbol(isDay: true)).symbolRenderingMode(.multicolor)
                            .font(.system(size: CardStyle.text(h, 0.26, min: 10))).frame(height: h * 0.32)
                        Text("\(Int(d.high.rounded()))°")
                            .font(.system(size: CardStyle.text(h, 0.24, min: 9.5), weight: .semibold)).monospacedDigit().foregroundStyle(.white)
                    }
                    .frame(maxWidth: .infinity)
                }
                if w.days.count < 2 {
                    Text(w.error ?? "Loading…").font(.system(size: CardStyle.text(h, 0.2))).foregroundStyle(CardStyle.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.trailing, h * 0.08)
        }
        .lineLimit(1)
    }

    /// Today's sky as its own little tile, with the temperature on it.
    private var today: some View {
        let inset = (h * 0.09).rounded()
        return ZStack(alignment: .bottomLeading) {
            SkyScene(sky: w.sky, isDay: w.isDay, sunX: 0.7, corner: CardStyle.radius(h) - inset)
            // A faint shade at the bottom keeps the number readable on bright clouds.
            LinearGradient(colors: [.clear, .black.opacity(0.22)], startPoint: .center, endPoint: .bottom)
                .clipShape(RoundedRectangle(cornerRadius: CardStyle.radius(h) - inset, style: .continuous))
            Text(w.temp.map { "\(Int($0.rounded()))°" } ?? "--")
                .font(.system(size: h * 0.4, weight: .semibold)).monospacedDigit()
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: 1.5, y: 0.5)
                .padding(.leading, h * 0.1)
                .padding(.bottom, h * 0.06)
        }
        .padding([.leading, .top, .bottom], inset)
        .help("\(w.sky.label)\(w.city.isEmpty ? "" : " in \(w.city)")")
    }
}

struct WeatherDetail: View {
    @ObservedObject var w: Weather
    var body: some View {
        DetailCard(title: w.city.isEmpty ? "Weather" : w.city, action: ("Open Weather", { Apps.open("com.apple.weather") })) {
            ZStack(alignment: .bottomLeading) {
                SkyScene(sky: w.sky, isDay: w.isDay, sunX: 0.8, corner: 12)
                VStack(alignment: .leading, spacing: 0) {
                    Text(w.temp.map { "\(Int($0.rounded()))°" } ?? "--").font(.system(size: 44, weight: .semibold, design: .rounded))
                    Text(w.sky.label).font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(.white).shadow(color: .black.opacity(0.4), radius: 2)
                .padding(12)
            }
            .frame(height: 118)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            HStack(spacing: 14) {
                if let f = w.feelsLike { stat("thermometer.medium", "Feels \(Int(f.rounded()))°") }
                stat("wind", "\(Int(w.wind.rounded())) km/h")
                stat("humidity.fill", "\(Int(w.humidity.rounded()))%")
            }

            HStack(spacing: 0) {
                ForEach(w.days.prefix(5)) { d in
                    VStack(spacing: 5) {
                        Text(d.id == w.days.first?.id ? "Today" : d.date.formatted(.dateTime.weekday(.abbreviated)))
                            .font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                        Image(systemName: d.sky.symbol(isDay: true)).symbolRenderingMode(.multicolor).font(.system(size: 17)).frame(height: 20)
                        Text("\(Int(d.high.rounded()))°").font(.system(size: 12, weight: .semibold))
                        Text("\(Int(d.low.rounded()))°").font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func stat(_ symbol: String, _ text: String) -> some View {
        Label(text, systemImage: symbol).font(.system(size: 11)).foregroundStyle(.secondary)
    }
}
