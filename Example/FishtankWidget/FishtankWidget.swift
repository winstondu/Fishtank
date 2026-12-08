import Fishtank
import SwiftUI
import WidgetKit

// MARK: - Timeline

struct FishEntry: TimelineEntry {
    let date: Date
}

struct FishProvider: TimelineProvider {
    func placeholder(in context: Context) -> FishEntry { FishEntry(date: .now) }

    func getSnapshot(in context: Context, completion: @escaping (FishEntry) -> Void) {
        completion(FishEntry(date: .now))
    }

    // One entry is enough: the animation runs out-of-process in SpringBoard via
    // `Text(_, style: .timer)`, so the extension never needs to wake up again.
    func getTimeline(in context: Context, completion: @escaping (Timeline<FishEntry>) -> Void) {
        let now = Date.now
        completion(Timeline(entries: [FishEntry(date: now)], policy: .after(now.addingTimeInterval(6 * 60 * 60))))
    }
}

// MARK: - Fish tank view

/// A single fish swimming back and forth across a blue tank.
///
/// The 2-second `TimerMask` cycle is split into 16 frames at 8 FPS:
/// frames 0–7 swim left → right during the first second, frames 8–15 swim
/// right → left during the second. Every frame is an opaque full-size layer
/// (water + fish), so the top-most visible layer is the current frame.
struct FishTankView: View {
    let date: Date

    private static let frameCount = 16
    private static let frameDuration: TimeInterval = 2.0 / Double(frameCount)

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                // Early half: frame 0 is the unmasked base; frames 1–7 fade in one by one.
                ForEach(0..<Self.frameCount / 2, id: \.self) { index in
                    if index == 0 {
                        frame(index, in: size)
                    } else {
                        frame(index, in: size)
                            .timerMask(
                                referenceDate: date,
                                offset: -Self.frameDuration * Double(index),
                                staticFallbackOpacity: 0
                            )
                    }
                }

                // Late half: only visible during the second second of each cycle.
                ZStack {
                    ForEach(Self.frameCount / 2..<Self.frameCount, id: \.self) { index in
                        frame(index, in: size)
                            .timerMask(
                                referenceDate: date,
                                offset: -Self.frameDuration * Double(index),
                                staticFallbackOpacity: 0
                            )
                    }
                }
                .timerMask(referenceDate: date, offset: 1.0, staticFallbackOpacity: 0)
            }
        }
    }

    /// One opaque frame: water plus the fish at its position for `index`.
    private func frame(_ index: Int, in size: CGSize) -> some View {
        let half = Self.frameCount / 2
        let swimmingRight = index < half
        // Ease in/out with a half cosine so the fish slows down at each wall.
        let progress = Double(index % half) / Double(half)
        let eased = (1 - cos(progress * .pi)) / 2
        let fishSize = min(size.width, size.height) * 0.34
        let travel = (size.width - fishSize) / 2 - 8
        let x = swimmingRight ? -travel + 2 * travel * eased : travel - 2 * travel * eased

        return ZStack {
            LinearGradient(
                colors: [Color(red: 0.10, green: 0.55, blue: 0.95), Color(red: 0.02, green: 0.20, blue: 0.55)],
                startPoint: .top,
                endPoint: .bottom
            )
            Image(systemName: "fish.fill")
                .resizable()
                .scaledToFit()
                .frame(width: fishSize, height: fishSize)
                .foregroundStyle(.orange)
                // The SF Symbol faces right; mirror it while swimming left.
                .scaleEffect(x: swimmingRight ? 1 : -1, y: 1)
                .offset(x: x)
        }
        .frame(width: size.width, height: size.height)
    }
}

// MARK: - Widget

struct FishtankWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FishtankWidget", provider: FishProvider()) { entry in
            FishTankView(date: entry.date)
                .containerBackground(for: .widget) { Color(red: 0.02, green: 0.20, blue: 0.55) }
        }
        .configurationDisplayName("Fishtank")
        .description("One fish, swimming back and forth.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

@main
struct FishtankWidgetBundle: WidgetBundle {
    var body: some Widget {
        FishtankWidget()
    }
}

#Preview(as: .systemMedium) {
    FishtankWidget()
} timeline: {
    FishEntry(date: .now)
}
