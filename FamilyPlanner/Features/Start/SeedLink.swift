import SwiftUI

/// How the seeds around the flower move: wide, quick swings so they look blown by the wind.
enum SeedMotion {
    /// Seconds for one swing from one end to the other.
    static let duration: Double = 3
    /// How far a seed travels to the side and upwards.
    static let sway = CGSize(width: 16, height: -22)
    /// Rotation in degrees to either side.
    static let swing: Double = 8

    /// Where a seed is between its two ends (0 and 1), soft at both of them. `time` in seconds.
    static func position(at time: TimeInterval, delay: Double) -> Double {
        (1 - cos((time - delay) / duration * .pi)) / 2
    }
}

/// A single drifting seed with a label and, if there is any, the news behind it. Tapping it opens a destination.
struct SeedLink: View {
    let title: String
    /// "4 heute", nil if nothing is waiting.
    let news: String?
    /// Ends the identifier "seed-…".
    let identifier: String
    /// Rotation of the seed in degrees.
    let tilt: Double
    /// Delay so the seeds do not move in lockstep.
    let driftDelay: Double
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// UI tests pass `-uitesting` so endless animations cannot stall them.
    private let isUITesting = ProcessInfo.processInfo.arguments.contains("-uitesting")

    private var animatesDrift: Bool { !reduceMotion && !isUITesting }

    /// The place comes from the time and counts for the seed as a whole. An endless animation would only carry what was
    /// there when it began: news that arrived later stood still beside their seed.
    var body: some View {
        TimelineView(.animation(paused: !animatesDrift)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let position = animatesDrift ? SeedMotion.position(at: time, delay: driftDelay) : 0
            seed
                .offset(x: SeedMotion.sway.width * (2 * position - 1), y: SeedMotion.sway.height * position)
                .rotationEffect(.degrees(SeedMotion.swing * (2 * position - 1)))
        }
    }

    private var seed: some View {
        Button(action: action) {
            VStack(spacing: -2) {
                SeedShape()
                    .stroke(Theme.seed, style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                    .frame(width: 42, height: 52)
                    .rotationEffect(.degrees(tilt))
                label
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .background(Theme.surface, in: Capsule())
                    .shadow(color: Theme.shadow, radius: 5, x: 0, y: 2)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel([title, news].compactMap { $0 }.joined(separator: ", "))
        .accessibilityIdentifier("seed-\(identifier)")
    }

    private var label: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.text)
            if let news {
                Text(news)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
            }
        }
        .lineLimit(1)
        .fixedSize()
    }
}

/// Stalk plus a fan of filaments, like a dandelion seed.
struct SeedShape: Shape {
    func path(in rect: CGRect) -> Path {
        let scaleX = rect.width / 56
        let scaleY = rect.height / 70
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * scaleX, y: rect.minY + y * scaleY)
        }

        var path = Path()
        path.move(to: point(28, 66))
        path.addLine(to: point(28, 30))
        let fanTips: [(CGFloat, CGFloat)] = [(28, 6), (16, 9), (40, 9), (8, 16), (48, 16), (3, 26), (53, 26)]
        for (tipX, tipY) in fanTips {
            path.move(to: point(28, 30))
            path.addLine(to: point(tipX, tipY))
        }
        path.addEllipse(in: CGRect(x: point(26, 60).x, y: point(26, 60).y, width: 4 * scaleX, height: 8 * scaleY))
        return path
    }
}
