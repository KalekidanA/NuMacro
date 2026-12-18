// Sources/Features/Today/TodayView.swift — Today tab: hero, one primary action, daily targets, trend weight and coach note.
//
// 1. Objective: see today's targets and take the one next step, logging a weigh-in.
// 2. Most important: the next action, calorie and protein targets, and trend weight.
// 3. Primary action: Log weight when today's weigh-in is missing. Once weighed in, Start workout takes
//    the primary slot; after a finished workout, Log food does (unless the goal-reached card shows, where
//    Switch to Maintain stands out). Log food is a quiet row until then.
// 4. Removed: extra dashboards, weigh-in history and Health detail; two target tiles, one note.
// 5. Feedback: the hero shows Day X, a checkmark confirms today's weigh-in, and the tiles update the moment
//    a weight or food is saved.
import NuMacroKit
import SwiftUI

struct TodayView: View {
    @Environment(AppModel.self) private var model
    var onStartWorkout: () -> Void = {}
    var onLogFood: () -> Void = {}

    var body: some View {
        TodayScreen(model: model, onStartWorkout: onStartWorkout, onLogFood: onLogFood)
    }
}

private struct TodayScreen: View {
    let model: AppModel
    let onStartWorkout: () -> Void
    let onLogFood: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    @State private var viewModel: TodayViewModel
    @State private var showingLogSheet = false
    @State private var showingGoalEditor = false
    @State private var showingCheckIn = false
    @State private var activeCheckIn: WeeklyCheckIn?
    @State private var tipsAreReady = false
    @State private var showingLearn = false
    @State private var showingMuscles = false
    @State private var learnLessonID: String?
    @State private var weeklyLesson: Lesson?
    /// Set by "Keep the plan" and "Keep going" so the card rests for this event and goal.
    @AppStorage("eventPlanKeptKey") private var eventPlanKeptKey = ""
    @AppStorage("eventEndHandledKey") private var eventEndHandledKey = ""

    init(model: AppModel, onStartWorkout: @escaping () -> Void, onLogFood: @escaping () -> Void) {
        self.model = model
        self.onStartWorkout = onStartWorkout
        self.onLogFood = onLogFood
        _viewModel = State(initialValue: TodayViewModel(model: model))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: -Theme.Radius.sheet) {
                HeroHeader(
                    title: LocalizedStringKey(viewModel.goalTitle),
                    subtitle: LocalizedStringKey(viewModel.goalDetail),
                    badge: "Day \(viewModel.dayNumber)",
                    imageName: HeroImage.name(for: model.nextWorkoutDay(on: .now)?.kind),
                    fallbackImageName: HeroImage.name(for: .today),
                    height: 320,
                    overlap: Theme.Radius.sheet
                )
                sheetContent
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(Theme.background.ignoresSafeArea())
        .sheet(isPresented: $showingLogSheet) {
            LogWeightSheet(viewModel: viewModel)
                .environment(model)
        }
        .sheet(isPresented: $showingGoalEditor) {
            NavigationStack {
                EditAnswersView(step: .goal)
            }
            .environment(model)
        }
        .sheet(isPresented: $showingCheckIn, onDismiss: { activeCheckIn = nil }) {
            if let activeCheckIn {
                WeeklyCheckInView(checkIn: activeCheckIn)
                    .environment(model)
            }
        }
        .sheet(isPresented: $showingLearn) {
            LearnView(initialLessonID: learnLessonID)
                .environment(model)
        }
        .sheet(isPresented: $showingMuscles) {
            muscleSheet
        }
        .task {
            viewModel.runWeeklyCheck()
            await model.loadMealPlanner()
            tipsAreReady = true
            let now = Date.now
            if let lesson = model.weeklyLesson(on: now) {
                weeklyLesson = lesson
                try? model.markWeeklyLessonShown(lesson.id, now: now)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            viewModel.runWeeklyCheck()
        }
        .sensoryFeedback(.success, trigger: viewModel.hasWeighedInToday)
        .sensoryFeedback(.success, trigger: model.profile?.goal)
    }

    private var sheetContent: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            if viewModel.showsEventCountdown, let plan = viewModel.eventPlan {
                eventCountdownRow(plan)
            }
            if viewModel.showsEventEnd && eventEndHandledKey != viewModel.eventCardKey {
                eventEndCard
            } else if let reached = viewModel.goalReached {
                GoalReachedCard(viewModel: viewModel, reached: reached) {
                    showingGoalEditor = true
                }
            } else if let plan = viewModel.needsMoreTimePlan, eventPlanKeptKey != viewModel.eventCardKey {
                eventReachableCard(plan)
            }
            primaryArea
            if let checkIn = model.weeklyCheckIn() {
                checkInCard(checkIn)
            }
            targetsSection
            trendSection
            coachNoteCard
            if tipsAreReady, let tip = model.tip() {
                tipCard(TipText.text(for: tip))
            }
            if let weeklyLesson {
                weeklyLessonCard(weeklyLesson)
            }
            learnRow
            muscleRow
            healthCard
        }
        .padding(.top, Theme.Spacing.xxl + 8)
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.bottom, Theme.Spacing.xxl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(
                topLeadingRadius: Theme.Radius.sheet,
                topTrailingRadius: Theme.Radius.sheet,
                style: .continuous
            )
            .fill(Theme.background)
        )
    }

    // MARK: Primary action

    @ViewBuilder private var primaryArea: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            if viewModel.hasWeighedInToday {
                weighInRow("Weighed in today", systemImage: "checkmark.circle.fill", tint: Theme.positive, action: "Log another")
                if viewModel.hasFinishedWorkoutToday {
                    completionRow("Workout done today")
                } else if viewModel.showsStartWorkout {
                    PrimaryButton("Start workout", systemImage: "play.fill", action: onStartWorkout)
                }
            } else if viewModel.showsGoalStyleCard {
                weighInRow("Today's weigh-in", systemImage: "scalemass", tint: Theme.textSecondary, action: "Log weight")
            } else {
                PrimaryButton("Log weight", systemImage: "scalemass", action: openLogSheet)
            }
            if viewModel.showsLogFoodPrimary {
                PrimaryButton("Log food", systemImage: "fork.knife", action: onLogFood)
            } else {
                logFoodRow
            }
        }
    }

    // MARK: Event

    /// A calm countdown under the hero. No red, no pressure.
    private func eventCountdownRow(_ plan: EventPlan) -> some View {
        HStack(spacing: Theme.Spacing.s) {
            Image(systemName: "calendar")
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Theme.accentText)
                .accessibilityHidden(true)
            Text(verbatim: viewModel.eventCountdownText(plan))
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.Spacing.l)
        .frame(minHeight: 48)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .stroke(Theme.surfaceBorder, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    /// Quiet card when the goal weight needs more time than the event date allows.
    private func eventReachableCard(_ plan: EventPlan) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel(LocalizedStringKey(EventText.sectionLabel))
            Text(verbatim: viewModel.eventReachableText(plan))
                .scaledFont(size: 17, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: EventText.choicesNote)
                .scaledFont(size: 14, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack { eventChoiceButtons }
                VStack(alignment: .leading, spacing: 0) { eventChoiceButtons }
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

    @ViewBuilder private var eventChoiceButtons: some View {
        quietEventButton(EventText.moveDate) { showingGoalEditor = true }
        Spacer(minLength: Theme.Spacing.s)
        quietEventButton(EventText.changeGoalWeight) { showingGoalEditor = true }
        Spacer(minLength: Theme.Spacing.s)
        quietEventButton(EventText.keepPlan) { eventPlanKeptKey = viewModel.eventCardKey }
    }

    /// The goal-reached style card after the event day has passed.
    private var eventEndCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel(LocalizedStringKey(EventText.eventDayLabel))
            Text(verbatim: viewModel.eventPassedText())
                .scaledFont(size: 17, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(viewModel.maintainText)
                .scaledFont(size: 14, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if let message = viewModel.goalErrorMessage {
                Text(message)
                    .scaledFont(size: 14, weight: .medium)
                    .foregroundStyle(Theme.accentText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            PrimaryButton("Switch to Maintain") {
                viewModel.switchToMaintain()
            }
            ViewThatFits(in: .horizontal) {
                HStack { eventEndQuietButtons }
                VStack(alignment: .leading, spacing: 0) { eventEndQuietButtons }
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

    @ViewBuilder private var eventEndQuietButtons: some View {
        quietEventButton(String(localized: "Set a new goal")) { showingGoalEditor = true }
        Spacer(minLength: Theme.Spacing.s)
        quietEventButton(String(localized: "Keep going")) {
            eventEndHandledKey = viewModel.eventCardKey
            viewModel.keepGoing()
        }
    }

    private func quietEventButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(verbatim: title)
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(Theme.accentText)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// A quiet card for the week's check-in. It never takes the primary slot.
    private func checkInCard(_ checkIn: WeeklyCheckIn) -> some View {
        Button {
            activeCheckIn = checkIn
            showingCheckIn = true
        } label: {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: "calendar.badge.checkmark")
                    .scaledFont(size: 18, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Your week is ready")
                        .scaledFont(size: 16, weight: .semibold)
                        .foregroundStyle(Theme.textPrimary)
                    Text(WeeklyCheckInText.title(weekNumber: checkIn.weekNumber))
                        .scaledFont(size: 13, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .scaledFont(size: 13, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Theme.Spacing.l)
            .frame(minHeight: 52)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text("Opens your weekly check-in"))
    }

    private var logFoodRow: some View {
        Button(action: onLogFood) {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: "fork.knife")
                    .scaledFont(size: 18, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                Text("Log food")
                    .scaledFont(size: 16, weight: .semibold)
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .scaledFont(size: 13, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Theme.Spacing.l)
            .frame(minHeight: 52)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text("Opens the Eat tab"))
    }

    private func completionRow(_ title: LocalizedStringKey) -> some View {
        HStack(spacing: Theme.Spacing.s) {
            Image(systemName: "checkmark.circle.fill")
                .scaledFont(size: 20, weight: .semibold)
                .foregroundStyle(Theme.positive)
                .accessibilityHidden(true)
            Text(title)
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.Spacing.l)
        .padding(.vertical, Theme.Spacing.m)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .stroke(Theme.surfaceBorder, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    private func openLogSheet() {
        viewModel.prepareEntry()
        showingLogSheet = true
    }

    private func weighInRow(
        _ title: LocalizedStringKey, systemImage: String, tint: Color, action: LocalizedStringKey
    ) -> some View {
        HStack(spacing: Theme.Spacing.s) {
            Image(systemName: systemImage)
                .scaledFont(size: 20, weight: .semibold)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(title)
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: Theme.Spacing.s)
            Button(action, action: openLogSheet)
                .scaledFont(size: 14, weight: .semibold)
                .foregroundStyle(Theme.accentText)
                .frame(minHeight: 44)
                .buttonStyle(.plain)
        }
        .padding(.horizontal, Theme.Spacing.l)
        .padding(.vertical, Theme.Spacing.xs)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .stroke(Theme.surfaceBorder, lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
    }

    // MARK: Tiles

    private var targetsSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("Today's targets")
            HStack(alignment: .top, spacing: Theme.Spacing.m) {
                StatTile(
                    label: LocalizedStringKey(viewModel.calorieTileLabel),
                    value: viewModel.calorieTileValue,
                    unit: "kcal",
                    caption: caption(viewModel.calorieTargetCaption)
                )
                StatTile(
                    label: LocalizedStringKey(viewModel.proteinTileLabel),
                    value: viewModel.proteinTileValue,
                    unit: "g",
                    caption: caption(viewModel.proteinTargetCaption)
                )
            }
        }
    }

    private func caption(_ text: String) -> LocalizedStringKey? {
        text.isEmpty ? nil : LocalizedStringKey(text)
    }

    private var trendSection: some View {
        StatTile(
            label: "Trend weight",
            value: viewModel.trendWeightText,
            unit: viewModel.trendWeightUnit,
            caption: LocalizedStringKey(viewModel.trendCaption)
        )
    }

    private var coachNoteCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Coach note")
            Text(viewModel.coachNote)
                .scaledFont(size: 15, weight: .medium)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.l)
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
        .accessibilityElement(children: .combine)
    }

    /// A quiet card with today's tip. No button, and never the accent color.
    private func tipCard(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Tip")
            Text(verbatim: text)
                .scaledFont(size: 15, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.l)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .stroke(Theme.surfaceBorder, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    // MARK: Learn

    /// A quiet card with the week's lesson. It never takes the primary slot.
    private func weeklyLessonCard(_ lesson: Lesson) -> some View {
        Button {
            learnLessonID = lesson.id
            showingLearn = true
        } label: {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                SectionLabel(LocalizedStringKey(LearnText.weeklyCardLabel))
                Text(verbatim: lesson.title)
                    .scaledFont(size: 17, weight: .semibold)
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: Theme.Spacing.xs) {
                    Text(verbatim: LearnText.readAction)
                        .scaledFont(size: 15, weight: .semibold)
                        .foregroundStyle(Theme.accentText)
                    Image(systemName: "chevron.right")
                        .scaledFont(size: 12, weight: .semibold)
                        .foregroundStyle(Theme.accentText)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.Spacing.l)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text("Opens this lesson"))
    }

    private var learnRow: some View {
        Button {
            learnLessonID = nil
            showingLearn = true
        } label: {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: "book")
                    .scaledFont(size: 18, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: LearnText.rowTitle)
                        .scaledFont(size: 16, weight: .semibold)
                        .foregroundStyle(Theme.textPrimary)
                    Text(verbatim: LearnText.rowSubtitle)
                        .scaledFont(size: 13, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .scaledFont(size: 13, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Theme.Spacing.l)
            .frame(minHeight: 52)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text("Opens the lessons"))
    }

    // MARK: Muscles this week

    /// A quiet row that opens the weekly muscle map, recomputed when the sheet opens.
    private var muscleRow: some View {
        Button {
            showingMuscles = true
        } label: {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: "figure.strengthtraining.traditional")
                    .scaledFont(size: 18, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("This week's muscles")
                        .scaledFont(size: 16, weight: .semibold)
                        .foregroundStyle(Theme.textPrimary)
                    Text("See what you've trained this week")
                        .scaledFont(size: 13, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .scaledFont(size: 13, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Theme.Spacing.l)
            .frame(minHeight: 52)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text("Opens this week's muscles"))
    }

    private var muscleSheet: some View {
        NavigationStack {
            ScrollView {
                WeeklyMuscleCard(summary: model.weeklyMuscleSummary(on: .now))
                    .padding(Theme.Spacing.xl)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(Text("This week's muscles"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showingMuscles = false }
                }
            }
        }
        .presentationDetents([.large])
    }

    // MARK: Apple Health

    @ViewBuilder private var healthCard: some View {
        switch model.healthStatus {
        case .notConnected:
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                SectionLabel("Apple Health")
                Text("Connect Apple Health to bring in weigh-ins from your smart scale.")
                    .scaledFont(size: 14, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let message = viewModel.healthErrorMessage {
                    Text(message)
                        .scaledFont(size: 13, weight: .medium)
                        .foregroundStyle(Theme.accentText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button {
                    Task { await viewModel.connectHealth() }
                } label: {
                    Text("Connect Apple Health")
                        .scaledFont(size: 15, weight: .semibold)
                        .foregroundStyle(Theme.accentText)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.Spacing.l)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )
        case .unavailable:
            Text("Apple Health isn't available on this device.")
                .scaledFont(size: 13, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        case .connected:
            EmptyView()
        }
    }
}

@MainActor
private func previewModel() -> AppModel? {
    guard let model = PreviewData.model() else { return nil }
    let now = Date.now
    let profile = UserProfile(
        name: "Alex",
        sex: .male,
        birthDate: Calendar.current.date(byAdding: .year, value: -30, to: now) ?? now,
        heightCm: 180,
        startWeightKg: 82.4,
        lifestyle: .light,
        goal: .loseFat,
        pace: .standard,
        targetWeightKg: 76,
        startDate: Calendar.current.date(byAdding: .day, value: -4, to: now) ?? now
    )
    try? model.completeOnboarding(profile, termsVersion: "1.0", now: now)
    return model
}

#Preview("Light") {
    if let model = previewModel() {
        TodayView()
            .environment(model)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = previewModel() {
        TodayView()
            .environment(model)
            .preferredColorScheme(.dark)
    }
}
