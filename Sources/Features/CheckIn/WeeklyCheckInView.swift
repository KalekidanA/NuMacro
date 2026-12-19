// Sources/Features/CheckIn/WeeklyCheckInView.swift — the weekly check-in: what was done, the calorie change and why.
//
// 1. Objective: see what happened this week and why the calorie target changed or stayed the same.
// 2. Most important: the week's numbers and the calorie target before and after.
// 3. Primary action: Continue, which closes the check-in for good.
// 4. Removed: charts, history and missed-day counts; only what was done and the one reason.
// 5. Feedback: the card on Today disappears once Continue is tapped, and rows without data stay hidden.
import NuMacroKit
import SwiftUI

struct WeeklyCheckInView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let checkIn: WeeklyCheckIn
    @State private var savedCount = 0
    @State private var isSaving = false

    private var units: UnitSystem {
        model.profile?.unitSystem ?? .regionDefault()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                header
                let rows = WeeklyCheckInText.doneRows(for: checkIn, units: units)
                if !rows.isEmpty {
                    doneCard(rows)
                }
                calorieCard
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.s)
            .padding(.bottom, Theme.Spacing.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .safeAreaInset(edge: .bottom) {
            PrimaryButton("Continue", systemImage: "checkmark") {
                continueToDone()
            }
            .disabled(isSaving)
            .opacity(isSaving ? 0.6 : 1)
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.vertical, Theme.Spacing.s)
            .background(Theme.background)
        }
        .background(Theme.background.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.Radius.sheet)
        .sheetAppearMotion()
        .sensoryFeedback(.success, trigger: savedCount)
    }

    private func continueToDone() {
        guard !isSaving else { return }
        isSaving = true
        model.markCheckInSeen()
        savedCount += 1
        dismiss()
    }

    // MARK: Pieces

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            SectionLabel("Weekly check")
            Text(WeeklyCheckInText.title(weekNumber: checkIn.weekNumber))
                .font(Fonts.display(size: 32, relativeTo: .title))
                .textCase(.uppercase)
                .foregroundStyle(Theme.textPrimary)
        }
        .accessibilityElement(children: .combine)
    }

    private func doneCard(_ rows: [WeeklyCheckInText.Row]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("What you did")
            ForEach(rows) { row in
                HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
                    Text(row.label)
                        .scaledFont(size: 15, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                    Spacer(minLength: Theme.Spacing.s)
                    Text(row.value)
                        .scaledFont(size: 15, weight: .semibold)
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.trailing)
                        .monospacedDigit()
                }
                .accessibilityElement(children: .combine)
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

    private var calorieCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("Calories")
            calorieRow("Before", value: WeeklyCheckInText.calorieValue(checkIn.caloriesBefore))
            calorieRow("Now", value: WeeklyCheckInText.calorieValue(checkIn.caloriesNow))
            Text(WeeklyCheckInText.reasonSentence(for: checkIn.reason))
                .scaledFont(size: 15, weight: .medium)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Theme.Spacing.xs)
            if let note = WeeklyCheckInText.foodLoggingNote(daysLogged: checkIn.daysLogged) {
                Text(note)
                    .scaledFont(size: 14, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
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

    private func calorieRow(_ label: LocalizedStringKey, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
            Text(label)
                .scaledFont(size: 15, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: Theme.Spacing.s)
            Text(value)
                .scaledFont(size: 17, weight: .bold)
                .foregroundStyle(Theme.textPrimary)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}
