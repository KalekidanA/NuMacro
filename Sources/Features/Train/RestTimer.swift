// Sources/Features/Train/RestTimer.swift — rest countdown stored as an end date, so it stays right after backgrounding.
import Foundation
import Observation
import SwiftUI

@MainActor
@Observable
final class RestTimer {
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let onChange: (@MainActor (Date?) -> Void)?
    private(set) var endsAt: Date?

    init(
        now: @escaping () -> Date = { .now },
        endsAt: Date? = nil,
        onChange: (@MainActor (Date?) -> Void)? = nil
    ) {
        self.now = now
        self.endsAt = endsAt
        self.onChange = onChange
    }

    /// Starts a rest of `seconds` from now. Zero or less clears the rest.
    func start(seconds: Int) {
        guard seconds > 0 else {
            clear()
            return
        }
        let end = now().addingTimeInterval(TimeInterval(seconds))
        endsAt = end
        onChange?(end)
    }

    func extend(by seconds: Int) {
        guard let endsAt, seconds > 0 else { return }
        let end = endsAt.addingTimeInterval(TimeInterval(seconds))
        self.endsAt = end
        onChange?(end)
    }

    func skip() {
        clear()
    }

    private func clear() {
        guard endsAt != nil else { return }
        endsAt = nil
        onChange?(nil)
    }

    var isSet: Bool {
        endsAt != nil
    }

    /// Whole seconds left at `date`. Zero at and after the end date.
    func remaining(at date: Date) -> Int {
        guard let endsAt else { return 0 }
        return max(0, Int(endsAt.timeIntervalSince(date).rounded(.up)))
    }

    /// "1:30", "0:45".
    static func timeText(seconds: Int) -> String {
        let clamped = max(0, seconds)
        return String(format: "%d:%02d", clamped / 60, clamped % 60)
    }
}

struct RestTimerBar: View {
    let timer: RestTimer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let remaining = timer.remaining(at: context.date)
            HStack(spacing: Theme.Spacing.m) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    SectionLabel("Rest")
                    if remaining > 0 {
                        Text(verbatim: RestTimer.timeText(seconds: remaining))
                            .font(Fonts.display(size: 28, relativeTo: .title3))
                            .foregroundStyle(Theme.textPrimary)
                            .contentTransition(reduceMotion ? .identity : .numericText())
                            .animation(Motion.resolved(Motion.snappy, reduceMotion: reduceMotion), value: remaining)
                            .accessibilityLabel(Text("\(remaining) seconds left"))
                    } else {
                        Text("Rest done")
                            .scaledFont(size: 17, weight: .bold)
                            .foregroundStyle(Theme.textPrimary)
                    }
                }
                Spacer(minLength: Theme.Spacing.s)
                if remaining > 0 {
                    Button("+30 s") {
                        timer.extend(by: 30)
                    }
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                    .padding(.horizontal, Theme.Spacing.m)
                    .frame(minHeight: 44)
                    .background(Theme.track, in: Capsule())
                    .buttonStyle(.plain)
                }
                Button(remaining > 0 ? "Skip" : "Done") {
                    timer.skip()
                }
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(Theme.textSecondary)
                .frame(minHeight: 44)
                .buttonStyle(.plain)
            }
            .padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
                    .shadow(color: Theme.cardShadow, radius: 2, x: 0, y: 1)
                    .shadow(color: Theme.cardShadow, radius: 20, x: 0, y: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )
            .sensoryFeedback(.success, trigger: remaining == 0)
        }
    }
}

#Preview("Light") {
    RestTimerBar(timer: previewTimer())
        .padding(Theme.Spacing.xl)
        .background(Theme.background)
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    RestTimerBar(timer: previewTimer())
        .padding(Theme.Spacing.xl)
        .background(Theme.background)
        .preferredColorScheme(.dark)
}

@MainActor
private func previewTimer() -> RestTimer {
    let timer = RestTimer()
    timer.start(seconds: 90)
    return timer
}
