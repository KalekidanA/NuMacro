// Sources/Features/Eat/EatView.swift — Eat tab: the day's food log (Log) or the planned meals (Plan).
//
// 1. Objective: see how the day is going and log food, or open the meal plan to log a planned meal.
// 2. Most important: calories left, then calories, protein, carbs and fat eaten against their targets, then the meals.
// 3. Primary action: Log food, which opens Add food (search, favorites, recents, quick add). Plan has its own.
// 4. Removed: barcode and charts; the segmented control keeps Log and Plan one tap apart.
// 5. Feedback: bars fill as food is logged, each meal shows its calorie sum, new food appears right away,
//    tapping an entry opens its portion sheet, and a deleted entry can be undone for 5 seconds.
import NuMacroKit
import SwiftUI

struct EatView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        EatScreen(model: model)
    }
}

private struct EatScreen: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let model: AppModel
    @State private var selectedDay: Date
    /// What today was when the screen was last opened.
    @State private var lastToday: Date
    @State private var sheet: EatSheet?
    @State private var errorMessage: String?
    @State private var pendingUndo: PendingUndo?
    @State private var undoTask: Task<Void, Never>?
    @State private var mode: EatMode = .log
    @State private var showsTargets = false

    private enum EatMode: String, CaseIterable, Identifiable {
        case log, plan

        var id: String { rawValue }
    }

    private struct PendingUndo: Identifiable {
        let message: String
        let entries: [FoodEntry]
        /// True for a delete (Undo puts it back), false for a log (Undo removes it).
        let restores: Bool
        let id: UUID
    }

    private enum EatSheet: Identifiable {
        case addFood(meal: Meal)
        case editEntry(FoodEntry)

        var id: String {
            switch self {
            case .addFood: "addFood"
            case .editEntry(let entry): entry.id.uuidString
            }
        }
    }

    init(model: AppModel, today: Date = .now) {
        self.model = model
        let start = model.calendar.startOfDay(for: today)
        _selectedDay = State(initialValue: start)
        _lastToday = State(initialValue: start)
    }

    // MARK: Data

    private var calendar: Calendar { model.calendar }
    private var today: Date { calendar.startOfDay(for: .now) }
    private var entries: [FoodEntry] { model.foodEntries(on: selectedDay) }
    private var totals: Nutrients { model.foodTotals(on: selectedDay) }
    private var dayTarget: DayTarget? { model.dayTarget(on: selectedDay) }
    private var planTargets: Targets? { model.targets(on: selectedDay) }
    private var caloriesLeft: Int? { model.caloriesLeft(on: selectedDay) }
    private var canGoForward: Bool { selectedDay < today }
    private var prefetchKey: String {
        "\(selectedDay.timeIntervalSince1970)-\(model.foodRevision)"
    }
    private var dayLabel: String {
        FoodText.dayLabel(for: selectedDay, today: today, calendar: calendar)
    }

    private var heroSubtitle: String {
        switch mode {
        case .log:
            return FoodText.eatSubtitle(coachMode: model.coachMode, caloriesLeft: caloriesLeft)
        case .plan:
            return String(localized: "Your meals for the week.")
        }
    }

    // MARK: Body

    var body: some View {
        List {
            topRow
            if !entries.isEmpty {
                ForEach(Meal.allCases, id: \.self) { meal in
                    MealSection(
                        meal: meal,
                        entries: entries.filter { $0.meal == meal },
                        onTap: { sheet = .editEntry($0) },
                        onDelete: delete
                    )
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .ignoresSafeArea(edges: .top)
        .task {
            await model.loadFoods()
        }
        .task(id: prefetchKey) {
            await model.prefetchFoodDay(selectedDay)
        }
        .task {
            await watchForMidnight()
        }
        .sheet(item: $sheet) { item in
            eatSheet(item)
        }
        .onAppear(perform: followToday)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { followToday() }
        }
        .onDisappear {
            undoTask?.cancel()
            undoTask = nil
            pendingUndo = nil
        }
        .onChange(of: mode) { _, _ in
            errorMessage = nil
        }
    }

    private var topRow: some View {
        VStack(spacing: -Theme.Radius.sheet) {
            HeroHeader(
                title: "Eat",
                subtitle: LocalizedStringKey(heroSubtitle),
                imageName: HeroImage.name(for: .eat),
                height: 280,
                overlap: Theme.Radius.sheet
            )
            sheetTop
        }
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }

    private var sheetTop: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            modePicker
            if mode == .log {
                logControls
                    .transition(Motion.transition(reduceMotion: reduceMotion))
            } else {
                PlanView(model: model)
                    .transition(Motion.transition(reduceMotion: reduceMotion))
            }
        }
        .padding(.top, Theme.Spacing.xxl + 8)
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.bottom, Theme.Spacing.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(
                topLeadingRadius: Theme.Radius.sheet,
                topTrailingRadius: Theme.Radius.sheet,
                style: .continuous
            )
            .fill(Theme.background)
        )
        .motion(mode, Motion.smooth)
    }

    private var modePicker: some View {
        Picker("Eat view", selection: $mode) {
            Text("Log").tag(EatMode.log)
            Text("Plan").tag(EatMode.plan)
        }
        .pickerStyle(.segmented)
        .sensoryFeedback(.selection, trigger: mode)
        .animation(Motion.resolved(Motion.smooth, reduceMotion: reduceMotion), value: mode)
    }

    private var logControls: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            PrimaryButton("Log food", systemImage: "fork.knife") {
                sheet = .addFood(meal: Meal.suggested(at: .now, calendar: calendar))
            }
            if let errorMessage {
                Text(errorMessage)
                    .scaledFont(size: 14, weight: .medium)
                    .foregroundStyle(Theme.accentText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let pendingUndo {
                undoRow(pendingUndo)
            }
            daySwitcher
            if FoodText.targetsHiddenUntilAsked(model.coachMode) && !showsTargets {
                showTargetsRow
            } else {
                macroBars
            }
            if model.coachMode == .shared {
                Text(verbatim: FoodText.sharedModeNote)
                    .scaledFont(size: 13, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if entries.isEmpty {
                Text("Nothing logged yet. Start with your next meal.")
                    .scaledFont(size: 15, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, Theme.Spacing.l)
            }
        }
    }

    @ViewBuilder private func eatSheet(_ item: EatSheet) -> some View {
        switch item {
        case .addFood(let meal):
            AddFoodView(day: selectedDay, meal: meal, onLogged: { entries in
                showLoggedUndo(entries)
            })
            .environment(model)
        case .editEntry(let entry):
            if let food = entry.food {
                PortionSheet(
                    food: food, day: selectedDay, meal: entry.meal,
                    initialAmount: entry.amount, editing: entry,
                    onDeleted: { deleted in showDeletedUndo(deleted) }
                )
                .environment(model)
            } else {
                QuickAddSheet(editing: entry)
                    .environment(model)
            }
        }
    }

    // MARK: Day switcher

    private var daySwitcher: some View {
        DaySwitcher(
            label: dayLabel,
            canGoForward: canGoForward,
            onBackward: { moveDay(-1) },
            onForward: { moveDay(1) }
        )
    }

    /// Without this, an app left open overnight would log breakfast to yesterday.
    private func followToday() {
        let now = today
        guard now != lastToday else { return }
        selectedDay = FoodLogTime.dayToShow(selected: selectedDay, lastToday: lastToday, today: now)
        lastToday = now
    }

    /// Moves Eat along to the new day when midnight passes while the app stays open.
    private func watchForMidnight() async {
        while !Task.isCancelled {
            let now = Date.now
            guard let midnight = FoodLogTime.nextMidnight(after: now, calendar: model.calendar) else { return }
            let delay = max(midnight.timeIntervalSince(now), 0.01)
            do {
                try await Task.sleep(for: .seconds(delay))
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            followToday()
        }
    }

    private func moveDay(_ offset: Int) {
        errorMessage = nil
        guard let moved = calendar.date(byAdding: .day, value: offset, to: selectedDay) else { return }
        let start = calendar.startOfDay(for: moved)
        if offset > 0 && start > today { return }
        selectedDay = start
    }

    // MARK: Bars

    private var macroBars: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            MacroBar(
                title: "Calories", eaten: totals.kcal, target: dayTarget?.calories,
                unit: "kcal", coachMode: model.coachMode
            )
            MacroBar(
                title: "Protein", eaten: totals.protein, target: dayTarget?.proteinGrams,
                unit: "g", coachMode: model.coachMode
            )
            MacroBar(title: "Carbs", eaten: totals.carbs, target: planTargets?.carbGrams, unit: "g")
            MacroBar(title: "Fat", eaten: totals.fat, target: planTargets?.fatGrams, unit: "g")
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    /// Independent mode keeps the targets behind a quiet tap.
    private var showTargetsRow: some View {
        Button {
            showsTargets = true
        } label: {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: "eye")
                    .scaledFont(size: 17, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                Text(verbatim: FoodText.showTargets)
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
            .cardSurface(elevated: false)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text("Shows your calorie and protein targets for today"))
    }

    // MARK: Undo

    private func undoRow(_ undo: PendingUndo) -> some View {
        HStack(spacing: Theme.Spacing.s) {
            Text(verbatim: undo.message)
                .scaledFont(size: 14, weight: .medium)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: Theme.Spacing.s)
            Button("Undo") {
                restore(undo)
            }
            .scaledFont(size: 15, weight: .semibold)
            .foregroundStyle(Theme.accentText)
            .frame(minHeight: 44)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, Theme.Spacing.l)
        .padding(.vertical, Theme.Spacing.xs)
        .cardSurface(elevated: false)
    }

    private func delete(_ entry: FoodEntry) {
        errorMessage = nil
        do {
            try model.deleteEntry(entry)
            showDeletedUndo(entry)
        } catch {
            errorMessage = String(localized: "We couldn't delete that entry. Please try again.")
        }
    }

    private func showDeletedUndo(_ entry: FoodEntry) {
        showUndo(
            message: String(localized: "Deleted \(entry.name)"), entries: [entry], restores: true
        )
    }

    /// Shown on Eat after a portion, quick add or described meal sheet logs food.
    private func showLoggedUndo(_ entries: [FoodEntry]) {
        guard !entries.isEmpty else { return }
        let message: String
        if entries.count == 1 {
            message = String(localized: "Logged \(entries[0].name)")
        } else {
            message = String(localized: "Logged \(entries.count) foods")
        }
        showUndo(message: message, entries: entries, restores: false)
    }

    private func showUndo(message: String, entries: [FoodEntry], restores: Bool) {
        undoTask?.cancel()
        let id = UUID()
        pendingUndo = PendingUndo(message: message, entries: entries, restores: restores, id: id)
        undoTask = Task {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled, pendingUndo?.id == id else { return }
            pendingUndo = nil
        }
    }

    private func restore(_ undo: PendingUndo) {
        undoTask?.cancel()
        errorMessage = nil
        do {
            for entry in undo.entries {
                if undo.restores {
                    try model.restoreEntry(entry)
                } else {
                    try model.deleteEntry(entry)
                }
            }
        } catch {
            errorMessage = undo.restores
                ? String(localized: "We couldn't put that entry back. Please try again.")
                : String(localized: "We couldn't undo that log. Please try again.")
        }
        pendingUndo = nil
    }
}

private struct MacroBar: View {
    let title: LocalizedStringKey
    let eaten: Double
    let target: Int?
    let unit: String
    var coachMode: CoachMode = .guided

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .scaledFont(size: 14, weight: .semibold)
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: Theme.Spacing.s)
                Text(verbatim: FoodText.progressText(eaten: eaten, target: target, unit: unit, coachMode: coachMode))
                    .scaledFont(size: 13, weight: .medium)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                    .monospacedDigit()
                    .contentTransition(reduceMotion ? .identity : .numericText())
                    .motion(eaten)
            }
            ProgressBar(progress: FoodText.progress(eaten: eaten, target: target))
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Light") {
    if let model = PreviewData.modelWithFood() {
        EatView()
            .environment(model)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = PreviewData.modelWithFood() {
        EatView()
            .environment(model)
            .preferredColorScheme(.dark)
    }
}
