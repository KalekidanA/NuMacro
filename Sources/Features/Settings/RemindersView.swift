// Sources/Features/Settings/RemindersView.swift — Settings > Reminders: pick which reminders NuMacro sends and when.
//
// 1. Objective: choose the reminders to get and the times they arrive.
// 2. Most important: the five switches, each with its time when on.
// 3. Primary action: flipping a switch. Quiet-day nudges need no setup and are only explained.
// 4. Removed: custom sounds, weekday pickers and notification history; workout reminders follow the plan.
// 5. Feedback: a switch applies at once and its time picker appears; denied permission shows a plain line and Open Settings.
import NuMacroKit
import SwiftUI
import UIKit

struct RemindersView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    /// Reminders waiting on a switch or time change; their controls stay disabled until it finishes.
    @State private var applying: Set<ReminderKind> = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                if model.reminderPermission == .denied {
                    deniedCard
                }
                remindersCard
                quietDaysCard
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.vertical, Theme.Spacing.l)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(Text(verbatim: ReminderText.title))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await model.refreshReminderPermission()
        }
    }

    // MARK: Reminders

    private var remindersCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel(LocalizedStringKey(ReminderText.title))
            Text(verbatim: ReminderText.intro)
                .scaledFont(size: 14, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                ForEach(Array(ReminderKind.allCases.enumerated()), id: \.element) { index, kind in
                    if index > 0 {
                        HairlineDivider()
                    }
                    reminderRow(kind)
                }
            }
            Text(verbatim: ReminderText.workoutDaysNote)
                .scaledFont(size: 13, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private func reminderRow(_ kind: ReminderKind) -> some View {
        let option = model.reminderSettings[kind]
        let isApplying = applying.contains(kind)
        return VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Toggle(isOn: Binding(
                get: { model.reminderSettings[kind].enabled },
                set: { newValue in
                    applyToggle(kind, enabled: newValue)
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: ReminderText.kindTitle(kind))
                        .scaledFont(size: 16, weight: .semibold)
                        .foregroundStyle(Theme.textPrimary)
                    Text(verbatim: detailText(kind))
                        .scaledFont(size: 13, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(Theme.accent)
            .frame(minHeight: 44)
            .disabled(isApplying)
            if option.enabled {
                HStack(spacing: Theme.Spacing.m) {
                    Text(verbatim: ReminderText.timeLabel)
                        .scaledFont(size: 14, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                    Spacer(minLength: Theme.Spacing.s)
                    DatePicker(
                        ReminderText.kindTitle(kind),
                        selection: timeBinding(kind),
                        displayedComponents: .hourAndMinute
                    )
                    .labelsHidden()
                    .tint(Theme.accent)
                    .disabled(isApplying)
                    .accessibilityLabel(Text(verbatim: ReminderText.kindTitle(kind)))
                    .sensoryFeedback(.selection, trigger: option.time)
                }
                .frame(minHeight: 44)
            }
        }
    }

    private func applyToggle(_ kind: ReminderKind, enabled: Bool) {
        guard !applying.contains(kind) else { return }
        applying.insert(kind)
        Task { @MainActor in
            await model.setReminder(kind, enabled: enabled, now: .now)
            applying.remove(kind)
        }
    }

    private func detailText(_ kind: ReminderKind) -> String {
        switch kind {
        case .workout:
            ReminderText.workoutDaysDetail(weekdays: model.workoutWeekdays, calendar: model.calendar)
        default:
            ReminderText.kindDetail(kind)
        }
    }

    private func timeBinding(_ kind: ReminderKind) -> Binding<Date> {
        let time = model.reminderSettings[kind].time
        let calendar = model.calendar
        let date = calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: .now) ?? .now
        return Binding(
            get: { date },
            set: { newDate in
                guard !applying.contains(kind) else { return }
                let parts = calendar.dateComponents([.hour, .minute], from: newDate)
                let updated = ReminderTime(
                    hour: parts.hour ?? time.hour,
                    minute: parts.minute ?? time.minute
                )
                applying.insert(kind)
                Task { @MainActor in
                    await model.setReminderTime(kind, time: updated, now: .now)
                    applying.remove(kind)
                }
            }
        )
    }

    // MARK: Denied permission

    private var deniedCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(verbatim: ReminderText.permissionDenied)
                .scaledFont(size: 14, weight: .medium)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            } label: {
                Text(verbatim: ReminderText.openSettings)
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Opens NuMacro in iPhone Settings."))
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    // MARK: Quiet days

    private var quietDaysCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel(LocalizedStringKey(ReminderText.quietDaysTitle))
            Text(verbatim: ReminderText.nudgeNote)
                .scaledFont(size: 14, weight: .regular)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: ReminderText.scheduleNote)
                .scaledFont(size: 13, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
            .fill(Theme.surface)
            .shadow(color: Theme.cardShadow, radius: 2, x: 0, y: 1)
            .shadow(color: Theme.cardShadow, radius: 20, x: 0, y: 8)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )
    }
}

#Preview("Light") {
    if let model = PreviewData.model() {
        NavigationStack {
            RemindersView()
        }
        .environment(model)
        .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = PreviewData.model() {
        NavigationStack {
            RemindersView()
        }
        .environment(model)
        .preferredColorScheme(.dark)
    }
}
