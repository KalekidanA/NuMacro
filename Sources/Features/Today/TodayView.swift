// Sources/Features/Today/TodayView.swift — Today tab: hero, one primary action, daily targets, trend weight and coach note.
//
// 1. Objective: see today's targets and take the one next step, logging a weigh-in.
// 2. Most important: the next action, calorie and protein targets, and trend weight.
// 3. Primary action: one action in fixed order: finish onboarding, weigh in, start today's workout,
//    log the next meal, else "You're set for today" (unless the goal-reached card shows, where
//    Switch to Maintain stands out).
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
    @Environment(\.openURL) private var openURL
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
    @State private var snapshot: TodaySnapshot?
    @State private var explanation: TodayExplanation?
    /// Set by "Keep the plan" and "Keep going" so the card rests for this event and goal.
    @AppStorage("eventPlanKeptKey") private var eventPlanKeptKey = ""
    @AppStorage("eventEndHandledKey") private var eventEndHandledKey = ""

    init(model: AppModel, onStartWorkout: @escaping () -> Void, onLogFood: @escaping () -> Void) {
        self.model = model
        self.onStartWorkout = onStartWorkout
        self.onLogFood = onLogFood
        _viewModel = State(initialValue: TodayViewModel(model: model, calendar: model.calendar))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: -Theme.Radius.sheet) {
                HeroHeader(
                    title: LocalizedStringKey(viewModel.goalTitle),
                    subtitle: LocalizedStringKey(viewModel.goalDetail),
                    badge: "Day \(viewModel.dayNumber)",
                    imageName: HeroImage.name(for: snapshot?.nextWorkoutKind),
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
                EditAnswersView(step: .goal, profile: model.profile, weightKg: model.currentWeightKg)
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
        .sheet(item: $explanation) { item in
            TodayExplanationSheet(explanation: item)
        }
        .task {
            await viewModel.watchForMidnight()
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
            snapshot = viewModel.makeSnapshot()
        }
        .task(id: snapshotKey) {
            snapshot = viewModel.makeSnapshot()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            viewModel.refreshDay()
            viewModel.runWeeklyCheck()
        }
        .sensoryFeedback(.success, trigger: model.profile?.goal)
    }

    /// Changes when saved data, the day or the planner changes, so the snapshot refreshes in a task.
    private var snapshotKey: String {
        "\(model.dataRevision)-\(model.foodCacheRevision)-\(model.mealPlanRevision)-\(viewModel.dayNumber)-\(viewModel.dayRevision)-\(tipsAreReady)"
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
            if let checkIn = snapshot?.checkIn {
                checkInCard(checkIn)
            }
            targetsSection
            trendSection
            coachNoteCard
            if tipsAreReady, let tip = snapshot?.tip {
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
        .motion(snapshotKey, Motion.smooth)
    }

    // MARK: Primary action

    @ViewBuilder private var primaryArea: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            if viewModel.showsGoalStyleCard {
                goalStyleActions
            } else {
                switch viewModel.primaryAction {
                case .finishOnboarding:
                    EmptyView()
                case .weighIn:
                    PrimaryButton("Log weight", systemImage: "scalemass", action: openLogSheet)
                    logFoodRow
                case .startWorkout:
                    weighInRow("Weighed in today", systemImage: "checkmark.circle.fill", tint: Theme.positive, action: "Log another")
                    PrimaryButton("Start workout", systemImage: "play.fill", action: onStartWorkout)
                    logFoodRow
                case .logNextMeal:
                    weighInRow("Weighed in today", systemImage: "checkmark.circle.fill", tint: Theme.positive, action: "Log another")
                    completionRow("Workout done today")
                    PrimaryButton("Log food", systemImage: "fork.knife", action: onLogFood)
                case .setForToday:
                    weighInRow("Weighed in today", systemImage: "checkmark.circle.fill", tint: Theme.positive, action: "Log another")
                    if viewModel.hasFinishedWorkoutToday {
                        completionRow("Workout done today")
                    }
                    completionRow("You're set for today")
                    logFoodRow
                }
            }
        }
    }

    /// The goal-reached and event-day cards own the primary slot, so Today's rows stay quiet beside them.
    private var goalStyleActions: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            if viewModel.hasWeighedInToday {
                weighInRow("Weighed in today", systemImage: "checkmark.circle.fill", tint: Theme.positive, action: "Log another")
                if viewModel.hasFinishedWorkoutToday {
                    completionRow("Workout done today")
                }
            } else {
                weighInRow("Today's weigh-in", systemImage: "scalemass", tint: Theme.textSecondary, action: "Log weight")
            }
            logFoodRow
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
        .cardSurface(elevated: false)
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
        .cardSurface(radius: Theme.Radius.cardLarge)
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
        .cardSurface(radius: Theme.Radius.cardLarge)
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
        QuietRow(
            title: "Your week is ready",
            subtitle: LocalizedStringKey(WeeklyCheckInText.title(weekNumber: checkIn.weekNumber)),
            systemImage: "calendar.badge.checkmark",
            hint: "Opens your weekly check-in"
        ) {
            activeCheckIn = checkIn
            showingCheckIn = true
        }
    }

    private var logFoodRow: some View {
        QuietRow(
            title: "Log food",
            systemImage: "fork.knife",
            hint: "Opens Add food",
            action: onLogFood
        )
    }

    private func completionRow(_ title: LocalizedStringKey) -> some View {
        HStack(spacing: Theme.Spacing.s) {
            Image(systemName: "checkmark.circle.fill")
                .scaledFont(size: 20, weight: .semibold)
                .foregroundStyle(Theme.positive)
                .bounceSymbol(value: title)
                .accessibilityHidden(true)
            Text(title)
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.Spacing.l)
        .padding(.vertical, Theme.Spacing.m)
        .cardSurface(elevated: false)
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
                .bounceSymbol(value: title)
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
        .cardSurface(elevated: false)
        .accessibilityElement(children: .contain)
    }

    // MARK: Tiles

    private var targetsSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("Today's targets")
            HStack(alignment: .top, spacing: Theme.Spacing.m) {
                explainableTile(
                    StatTile(
                        label: LocalizedStringKey(viewModel.calorieTileLabel),
                        value: viewModel.calorieTileValue,
                        unit: "kcal",
                        caption: caption(viewModel.calorieTargetCaption)
                    ),
                    explanation: TodayExplanation(
                        id: "calories", title: "Calories", text: viewModel.calorieExplanation
                    )
                )
                explainableTile(
                    StatTile(
                        label: LocalizedStringKey(viewModel.proteinTileLabel),
                        value: viewModel.proteinTileValue,
                        unit: "g",
                        caption: caption(viewModel.proteinTargetCaption)
                    ),
                    explanation: TodayExplanation(
                        id: "protein", title: "Protein", text: viewModel.proteinExplanation
                    )
                )
            }
        }
    }

    /// A tile that explains in one plain sentence how its number was set.
    private func explainableTile<Content: View>(_ tile: Content, explanation: TodayExplanation) -> some View {
        Button {
            self.explanation = explanation
        } label: {
            tile.overlay(alignment: .topTrailing) {
                Image(systemName: "info.circle")
                    .scaledFont(size: 14, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
                    .padding(Theme.Spacing.m)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Shows how this number was set"))
    }

    private func caption(_ text: String) -> LocalizedStringKey? {
        text.isEmpty ? nil : LocalizedStringKey(text)
    }

    private var trendSection: some View {
        explainableTile(
            StatTile(
                label: "Trend weight",
                value: viewModel.trendWeightText,
                unit: viewModel.trendWeightUnit,
                caption: LocalizedStringKey(viewModel.trendCaption)
            ),
            explanation: TodayExplanation(
                id: "trend", title: "Trend weight", text: viewModel.trendWeightExplanation
            )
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
        .cardSurface()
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
        .cardSurface(elevated: false)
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
            .cardSurface(elevated: false)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text("Opens this lesson"))
    }

    private var learnRow: some View {
        QuietRow(
            title: LocalizedStringKey(LearnText.rowTitle),
            subtitle: LocalizedStringKey(LearnText.rowSubtitle),
            systemImage: "book",
            hint: "Opens the lessons"
        ) {
            learnLessonID = nil
            showingLearn = true
        }
    }

    // MARK: Muscles this week

    /// A quiet row that opens the weekly muscle map, recomputed when the sheet opens.
    private var muscleRow: some View {
        QuietRow(
            title: "This week's muscles",
            subtitle: "See what you've trained this week",
            systemImage: "figure.strengthtraining.traditional",
            hint: "Opens this week's muscles"
        ) {
            showingMuscles = true
        }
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
        .sheetStyle()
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
                if viewModel.healthAccessDenied {
                    openSettingsButton
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.Spacing.l)
            .cardSurface(elevated: false)
        case .unavailable:
            Text("Apple Health isn't available on this device.")
                .scaledFont(size: 13, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        case .connected:
            if model.healthReadEmpty {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    SectionLabel("Apple Health")
                    Text("No weigh-ins from Apple Health have come through yet. If your scale writes there, check that NuMacro can read weight in iPhone Settings.")
                        .scaledFont(size: 14, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    openSettingsButton
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Theme.Spacing.l)
                .cardSurface(elevated: false)
            }
        }
    }

    private var openSettingsButton: some View {
        Button {
            if let url = URL(string: UIApplication.openSettingsURLString) {
                openURL(url)
            }
        } label: {
            Text("Open Settings")
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(Theme.accentText)
                .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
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
