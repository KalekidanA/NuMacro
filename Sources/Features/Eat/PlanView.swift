// Sources/Features/Eat/PlanView.swift — Eat > Plan: one day of planned meals with a primary log button and swaps.
//
// 1. Objective: see what to eat today or later this week and log the next planned meal in one tap.
// 2. Most important: the next meal to log, then each meal's recipe, calories, protein and time.
// 3. Primary action: Log breakfast (or the next meal today that isn't logged yet).
// 4. Removed: food search, macros bars and past days; Plan only covers today to the end of this week.
// 5. Feedback: a logged meal shows a checkmark and "Logged" with a "Logged lunch · Undo" row for 5 seconds,
//    the primary button moves to the next meal, a swap saves with a haptic and closes, and saving errors
//    show in plain text. Quiet rows open the grocery list and the cook-ahead plan for the rest of the week.
import NuMacroKit
import SwiftUI

struct PlanView: View {
    let model: AppModel

    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedDay: Date
    /// What today was when the view last checked.
    @State private var lastToday: Date
    @State private var sheet: PlanSheet?
    @State private var sheetDayMeals: [PlannedMeal] = []
    @State private var errorMessage: String?
    @State private var saveCount = 0
    @State private var isSaving = false
    @State private var pendingUndo: PendingUndo?
    @State private var undoTask: Task<Void, Never>?
    /// The day whose plan has been prepared in a task, so the cards never draw an unprepared week.
    @State private var preparedDay: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct PendingUndo: Identifiable {
        let message: String
        let entry: FoodEntry
        let id: UUID
    }

    private enum PlanSheet: Identifiable {
        case recipe(PlannedMeal)
        case swap(PlannedMeal)
        case grocery
        case prep

        var id: String {
            switch self {
            case .recipe(let planned): "recipe-\(planned.meal.rawValue)-\(planned.recipeID)"
            case .swap(let planned): "swap-\(planned.meal.rawValue)-\(planned.recipeID)"
            case .grocery: "grocery"
            case .prep: "prep"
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
    private var lastDayOfWeek: Date { PlanText.lastDayOfWeek(containing: today, calendar: calendar) }
    private var groceryStartDay: Date { PlanText.groceryStartDay(today: today, calendar: calendar) }
    private var canGoBackward: Bool { selectedDay > today }
    private var canGoForward: Bool { selectedDay < lastDayOfWeek }
    private var dayLabel: String {
        FoodText.dayLabel(for: selectedDay, today: today, calendar: calendar)
    }
    private var isPrepared: Bool { model.mealPlannerIsReady && preparedDay == selectedDay }
    private var planKey: String {
        "\(selectedDay.timeIntervalSince1970)-\(model.cacheRevision)-\(model.mealPlannerIsReady)"
    }

    // MARK: Body

    var body: some View {
        let planned = model.plannedMeals(on: selectedDay)
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            if isPrepared, let primary = primaryMeal(in: planned) {
                PrimaryButton(LocalizedStringKey(PlanText.logTitle(for: primary.meal)), systemImage: "fork.knife") {
                    log(primary)
                }
                .disabled(isSaving)
                .opacity(isSaving ? 0.6 : 1)
            }
            if let errorMessage {
                Text(verbatim: errorMessage)
                    .scaledFont(size: 14, weight: .medium)
                    .foregroundStyle(Theme.accentText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let pendingUndo {
                undoRow(pendingUndo)
            }
            daySwitcher
            if isPrepared {
                VStack(spacing: Theme.Spacing.m) {
                    ForEach(Meal.allCases, id: \.self) { meal in
                        card(for: meal, in: planned)
                    }
                }
                weekTools
            } else {
                loadingCard
            }
        }
        .task(id: planKey) {
            await model.loadMealPlanner()
            model.prepareMealPlan(on: selectedDay)
            preparedDay = selectedDay
        }
        .onAppear(perform: followToday)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { followToday() }
        }
        .onChange(of: selectedDay) { _, _ in
            clearUndo()
        }
        .onDisappear {
            clearUndo()
        }
        .sheet(item: $sheet) { item in
            sheetContent(item)
        }
        .sensoryFeedback(.success, trigger: saveCount)
        .motion(saveCount, Motion.smooth)
    }

    // MARK: Pieces

    private func card(for meal: Meal, in planned: [PlannedMeal]) -> some View {
        let mealPlan = planned.first { $0.meal == meal }
        return PlannedMealCard(
            meal: meal,
            planned: mealPlan,
            recipe: mealPlan.flatMap { model.recipe($0.recipeID) },
            isLogged: mealPlan.map { model.isLogged($0, on: selectedDay) } ?? false,
            onOpen: {
                if let mealPlan {
                    sheetDayMeals = planned
                    sheet = .recipe(mealPlan)
                }
            },
            onSwap: {
                if let mealPlan { sheet = .swap(mealPlan) }
            }
        )
    }

    private var weekTools: some View {
        VStack(spacing: 0) {
            toolRow(title: PlanText.groceryListTitle, systemImage: "cart", hint: "Opens the grocery list.") {
                sheet = .grocery
            }
            HairlineDivider()
                .padding(.leading, 52)
            toolRow(title: PlanText.cookAheadTitle, systemImage: "calendar", hint: "Opens the cook-ahead plan.") {
                sheet = .prep
            }
        }
        .cardSurface()
    }

    private func toolRow(
        title: String, systemImage: String, hint: LocalizedStringKey, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.m) {
                Image(systemName: systemImage)
                    .scaledFont(size: 17, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                Text(verbatim: title)
                    .scaledFont(size: 16, weight: .semibold)
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: Theme.Spacing.s)
                Image(systemName: "chevron.right")
                    .scaledFont(size: 13, weight: .bold)
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Theme.Spacing.l)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityHint(Text(hint))
    }

    private var daySwitcher: some View {
        DaySwitcher(
            label: dayLabel,
            canGoBackward: canGoBackward,
            canGoForward: canGoForward,
            onBackward: { moveDay(-1) },
            onForward: { moveDay(1) }
        )
    }

    private var loadingCard: some View {
        HStack(spacing: Theme.Spacing.m) {
            ProgressView()
                .tint(Theme.accent)
            Text(verbatim: PlanText.loading)
                .scaledFont(size: 15, weight: .medium)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        .cardSurface()
        .accessibilityElement(children: .combine)
    }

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

    @ViewBuilder private func sheetContent(_ item: PlanSheet) -> some View {
        switch item {
        case .recipe(let planned):
            RecipeSheet(planned: planned, day: selectedDay, dayMeals: sheetDayMeals)
                .environment(model)
        case .swap(let planned):
            MealSwapSheet(planned: planned, day: selectedDay)
                .environment(model)
        case .grocery:
            GroceryView(startDay: groceryStartDay)
                .environment(model)
        case .prep:
            PrepPlanView(startDay: groceryStartDay)
                .environment(model)
        }
    }

    // MARK: Actions

    /// The next planned meal to log, only on today.
    private func primaryMeal(in planned: [PlannedMeal]) -> PlannedMeal? {
        guard calendar.isDate(selectedDay, inSameDayAs: today) else { return nil }
        let logged = Set(planned.filter { model.isLogged($0, on: selectedDay) }.map(\.meal))
        guard let meal = PlanText.primaryMeal(planned: planned, logged: logged) else { return nil }
        return planned.first { $0.meal == meal }
    }

    private func log(_ planned: PlannedMeal) {
        guard !isSaving else { return }
        isSaving = true
        errorMessage = nil
        do {
            let date = FoodLogTime.date(on: selectedDay, meal: planned.meal, calendar: calendar, now: .now)
            if let entry = try model.logPlannedMeal(planned, on: date) {
                showLoggedUndo(entry: entry, meal: planned.meal)
            }
            saveCount += 1
        } catch {
            errorMessage = PlanText.logFailure
        }
        isSaving = false
    }

    private func showLoggedUndo(entry: FoodEntry, meal: Meal) {
        undoTask?.cancel()
        let id = UUID()
        pendingUndo = PendingUndo(message: PlanText.loggedMealMessage(meal: meal), entry: entry, id: id)
        undoTask = Task {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled, pendingUndo?.id == id else { return }
            pendingUndo = nil
        }
    }

    private func restore(_ undo: PendingUndo) {
        undoTask?.cancel()
        undoTask = nil
        errorMessage = nil
        do {
            try model.deleteEntry(undo.entry)
        } catch {
            errorMessage = PlanText.undoLogFailure
        }
        pendingUndo = nil
    }

    private func clearUndo() {
        undoTask?.cancel()
        undoTask = nil
        pendingUndo = nil
    }

    private func moveDay(_ offset: Int) {
        errorMessage = nil
        guard let moved = calendar.date(byAdding: .day, value: offset, to: selectedDay) else { return }
        let start = calendar.startOfDay(for: moved)
        if start < today || start > lastDayOfWeek { return }
        selectedDay = start
    }

    /// Keeps the screen on today when the app was left open overnight, and never shows a past day.
    private func followToday() {
        let now = today
        guard now != lastToday else {
            if selectedDay < now { selectedDay = now }
            return
        }
        selectedDay = selectedDay == lastToday ? now : max(selectedDay, now)
        if selectedDay > lastDayOfWeek { selectedDay = now }
        lastToday = now
    }
}

#Preview("Light") {
    if let model = PreviewData.modelWithFood() {
        ScrollView {
            PlanView(model: model)
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.vertical, Theme.Spacing.l)
        }
        .background(Theme.background)
        .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = PreviewData.modelWithFood() {
        ScrollView {
            PlanView(model: model)
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.vertical, Theme.Spacing.l)
        }
        .background(Theme.background)
        .preferredColorScheme(.dark)
    }
}
