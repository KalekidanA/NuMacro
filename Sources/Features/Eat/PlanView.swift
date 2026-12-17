// Sources/Features/Eat/PlanView.swift — Eat > Plan: one day of planned meals with a primary log button and swaps.
//
// 1. Objective: see what to eat today or later this week and log the next planned meal in one tap.
// 2. Most important: the next meal to log, then each meal's recipe, calories, protein and time.
// 3. Primary action: Log breakfast (or the next meal today that isn't logged yet).
// 4. Removed: food search, macros bars and past days; Plan only covers today to the end of this week.
// 5. Feedback: a logged meal shows a checkmark and "Logged", the primary button moves to the next meal,
//    a swap saves with a haptic and closes, and saving errors show in plain text. Quiet rows open the
//    grocery list and the cook-ahead plan for the rest of the week.
import NuMacroKit
import SwiftUI

struct PlanView: View {
    let model: AppModel

    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedDay: Date
    /// What today was when the view last checked.
    @State private var lastToday: Date
    @State private var sheet: PlanSheet?
    @State private var errorMessage: String?
    @State private var saveCount = 0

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

    // MARK: Body

    var body: some View {
        let planned = model.plannedMeals(on: selectedDay)
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            if model.mealPlannerIsReady, let primary = primaryMeal(in: planned) {
                PrimaryButton(LocalizedStringKey(PlanText.logTitle(for: primary.meal)), systemImage: "fork.knife") {
                    log(primary)
                }
            }
            if let errorMessage {
                Text(verbatim: errorMessage)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.accentText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            daySwitcher
            if model.mealPlannerIsReady {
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
        .task {
            await model.loadMealPlanner()
        }
        .onAppear(perform: followToday)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { followToday() }
        }
        .sheet(item: $sheet) { item in
            sheetContent(item)
        }
        .sensoryFeedback(.success, trigger: saveCount)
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
                if let mealPlan { sheet = .recipe(mealPlan) }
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
            Rectangle()
                .fill(Theme.track)
                .frame(height: 1)
                .padding(.leading, 52)
            toolRow(title: PlanText.cookAheadTitle, systemImage: "calendar", hint: "Opens the cook-ahead plan.") {
                sheet = .prep
            }
        }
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
    }

    private func toolRow(
        title: String, systemImage: String, hint: LocalizedStringKey, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.m) {
                Image(systemName: systemImage)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.accentText)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                Text(verbatim: title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: Theme.Spacing.s)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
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
        HStack(spacing: Theme.Spacing.s) {
            Button {
                moveDay(-1)
            } label: {
                circle("chevron.left")
            }
            .buttonStyle(.plain)
            .disabled(!canGoBackward)
            .opacity(canGoBackward ? 1 : 0.35)
            .accessibilityLabel(Text("Previous day"))
            Spacer(minLength: 0)
            Text(verbatim: dayLabel)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 0)
            Button {
                moveDay(1)
            } label: {
                circle("chevron.right")
            }
            .buttonStyle(.plain)
            .disabled(!canGoForward)
            .opacity(canGoForward ? 1 : 0.35)
            .accessibilityLabel(Text("Next day"))
        }
    }

    private func circle(_ systemImage: String) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(Theme.textPrimary)
            .frame(width: 44, height: 44)
            .background(Circle().fill(Theme.surface))
            .overlay(Circle().stroke(Theme.surfaceBorder, lineWidth: 1))
    }

    private var loadingCard: some View {
        HStack(spacing: Theme.Spacing.m) {
            ProgressView()
                .tint(Theme.accent)
            Text(verbatim: PlanText.loading)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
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

    @ViewBuilder private func sheetContent(_ item: PlanSheet) -> some View {
        switch item {
        case .recipe(let planned):
            RecipeSheet(planned: planned)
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
        errorMessage = nil
        do {
            let date = FoodLogTime.date(on: selectedDay, meal: planned.meal, calendar: calendar, now: .now)
            try model.logPlannedMeal(planned, on: date)
            saveCount += 1
        } catch {
            errorMessage = PlanText.logFailure
        }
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
