// Sources/Features/Today/GoalReachedCard.swift — Today's note when trend weight reaches the goal weight, with the choices for what comes next.
import NuMacroKit
import SwiftUI

struct GoalReachedCard: View {
    let viewModel: TodayViewModel
    let reached: GoalReached
    let onSetNewGoal: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel(viewModel.hasNoGoalWeight ? "Time to hold steady" : "Goal reached")
            Text(viewModel.goalReachedText(reached))
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(viewModel.maintainText)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if let message = viewModel.goalErrorMessage {
                Text(message)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.accentText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            PrimaryButton("Switch to Maintain") {
                viewModel.switchToMaintain()
            }
            ViewThatFits(in: .horizontal) {
                HStack { quietButtons }
                VStack(alignment: .leading, spacing: 0) { quietButtons }
            }
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.cardLarge, style: .continuous)
                .fill(Theme.surface)
                .shadow(color: Theme.cardShadow, radius: 2, x: 0, y: 1)
                .shadow(color: Theme.cardShadow, radius: 20, x: 0, y: 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.cardLarge, style: .continuous)
                .stroke(Theme.surfaceBorder, lineWidth: 1)
        )
    }

    @ViewBuilder private var quietButtons: some View {
        quietButton("Set a new goal", action: onSetNewGoal)
        if reached.canKeepGoing {
            Spacer(minLength: Theme.Spacing.s)
            quietButton("Keep going") { viewModel.keepGoing() }
        }
    }

    private func quietButton(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.accentText)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

@MainActor
private func previewCard() -> some View {
    let reached = GoalReached(goalKg: 76, trendKg: 75.9, changeKg: -6.5, canKeepGoing: true)
    return Group {
        if let model = PreviewData.model() {
            GoalReachedCard(viewModel: TodayViewModel(model: model), reached: reached) {}
                .padding(Theme.Spacing.xl)
                .background(Theme.background)
        }
    }
}

#Preview("Light") {
    previewCard().preferredColorScheme(.light)
}

#Preview("Dark") {
    previewCard().preferredColorScheme(.dark)
}
