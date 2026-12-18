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
        let entry: FoodEntry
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
        .sheet(item: $sheet) { item in
            eatSheet(item)
        }
        .onAppear(perform: followToday)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { followToday() }
        }
        .onDisappear {
            undoTask?.cancel()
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
            } else {
                PlanView(model: model)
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
    }

    private var modePicker: some View {
        Picker("Eat view", selection: $mode) {
            Text("Log").tag(EatMode.log)
            Text("Plan").tag(EatMode.plan)
        }
        .pickerStyle(.segmented)
    }

    private var logControls: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            PrimaryButton("Log food", systemImage: "fork.knife") {
                sheet = .addFood(meal: Meal.suggested(at: .now, calendar: calendar))
            }
            if let errorMessage {
                Text(errorMessage)
                    .font(.system(size: 14, weight: .medium))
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
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if entries.isEmpty {
                Text("Nothing logged yet. Start with your next meal.")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, Theme.Spacing.l)
            }
        }
    }

    @ViewBuilder private func eatSheet(_ item: EatSheet) -> some View {
        switch item {
        case .addFood(let meal):
            AddFoodView(day: selectedDay, meal: meal)
                .environment(model)
        case .editEntry(let entry):
            if let food = entry.food {
                PortionSheet(
                    food: food, day: selectedDay, meal: entry.meal,
                    initialAmount: entry.amount, editing: entry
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
        HStack(spacing: Theme.Spacing.s) {
            Button {
                moveDay(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.surface))
                    .overlay(Circle().stroke(Theme.surfaceBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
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
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.surface))
                    .overlay(Circle().stroke(Theme.surfaceBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(!canGoForward)
            .opacity(canGoForward ? 1 : 0.35)
            .accessibilityLabel(Text("Next day"))
        }
    }

    /// Without this, an app left open overnight would log breakfast to yesterday.
    private func followToday() {
        let now = today
        guard now != lastToday else { return }
        selectedDay = FoodLogTime.dayToShow(selected: selectedDay, lastToday: lastToday, today: now)
        lastToday = now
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

    /// Independent mode keeps the targets behind a quiet tap.
    private var showTargetsRow: some View {
        Button {
            showsTargets = true
        } label: {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: "eye")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.accentText)
                    .accessibilityHidden(true)
                Text(verbatim: FoodText.showTargets)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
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
        .accessibilityHint(Text("Shows your calorie and protein targets for today"))
    }

    // MARK: Undo

    private func undoRow(_ undo: PendingUndo) -> some View {
        HStack(spacing: Theme.Spacing.s) {
            Text("Deleted \(undo.entry.name)")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
            Spacer(minLength: Theme.Spacing.s)
            Button("Undo") {
                restore(undo)
            }
            .font(.system(size: 15, weight: .semibold))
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
    }

    private func delete(_ entry: FoodEntry) {
        errorMessage = nil
        do {
            try model.deleteEntry(entry)
            showUndo(for: entry)
        } catch {
            errorMessage = String(localized: "We couldn't delete that entry. Please try again.")
        }
    }

    private func showUndo(for entry: FoodEntry) {
        undoTask?.cancel()
        let id = UUID()
        pendingUndo = PendingUndo(entry: entry, id: id)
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
            try model.restoreEntry(undo.entry)
        } catch {
            errorMessage = String(localized: "We couldn't put that entry back. Please try again.")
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

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: Theme.Spacing.s)
                Text(verbatim: FoodText.progressText(eaten: eaten, target: target, unit: unit, coachMode: coachMode))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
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
