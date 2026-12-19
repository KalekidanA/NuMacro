// Sources/Features/Learn/SkillCheckView.swift — one multiple-choice skill check with its reason.
//
// 1. Objective: answer one question that checks a lesson idea.
// 2. Most important: the question and three clear options.
// 3. Primary action: tapping an option. No words like right, wrong or score appear.
// 4. Removed: timers, points and pass marks.
// 5. Feedback: the chosen option gets the accent border and the reason shows right below.
import NuMacroKit
import SwiftUI

struct SkillCheckView: View {
    let question: String
    let options: [String]
    let reason: String
    let selected: Int?
    let onSelect: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Text(verbatim: question)
                .scaledFont(size: 17, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: Theme.Spacing.s) {
                ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                    optionButton(option, index: index)
                }
            }
            if let selected, options.indices.contains(selected) {
                reasonRow
                    .transition(.opacity)
            }
        }
        .sensoryFeedback(.selection, trigger: selected)
        .motion(selected)
    }

    private func optionButton(_ option: String, index: Int) -> some View {
        let isSelected = selected == index
        return Button {
            guard selected == nil else { return }
            onSelect(index)
        } label: {
            HStack(spacing: Theme.Spacing.s) {
                Text(verbatim: option)
                    .scaledFont(size: 15, weight: isSelected ? .semibold : .regular)
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .scaledFont(size: 17, weight: .semibold)
                        .foregroundStyle(Theme.accentText)
                        .bounceSymbol(value: isSelected)
                        .transition(.opacity)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.m)
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(isSelected ? Theme.accent : Theme.surfaceBorder, lineWidth: isSelected ? 2 : 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var reasonRow: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.s) {
            Image(systemName: "lightbulb")
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(Theme.accentText)
                .accessibilityHidden(true)
            Text(verbatim: reason)
                .scaledFont(size: 15, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Theme.Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .stroke(Theme.surfaceBorder, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: "\(LearnText.answerHint): \(reason)"))
    }
}
