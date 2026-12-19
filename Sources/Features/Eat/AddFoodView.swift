// Sources/Features/Eat/AddFoodView.swift — log food: search, barcode scan, favorites and recents.
//
// 1. Objective: find a food quickly and log it to the chosen meal.
// 2. Most important: the search field and scan button, then the food rows with their amount and calories.
// 3. Primary action: tapping a food opens its portion sheet; favorites and recents also log in one tap.
// 4. Removed: meal descriptions on phones without Apple Intelligence, nutrient charts and filters.
// 5. Feedback: results update as you type, a loading row shows until foods are ready, one-tap rows show
//    "Logged" with a haptic, barcode lookups say what is happening, and errors show in plain text.
import NuMacroKit
import SwiftUI

struct AddFoodView: View {
    @Environment(AppModel.self) private var model
    let day: Date
    let meal: Meal
    /// Called with the new entries when a portion, quick add or described sheet logs food.
    var onLogged: (([FoodEntry]) -> Void)? = nil

    var body: some View {
        AddFoodScreen(model: model, day: day, meal: meal, onLogged: onLogged)
    }
}

private struct AddFoodScreen: View {
    @Environment(\.dismiss) private var dismiss
    let model: AppModel
    let day: Date
    let onLogged: (([FoodEntry]) -> Void)?
    @State private var viewModel: AddFoodViewModel
    @State private var sheet: AddFoodSheet?
    @State private var afterCustomFood: Food?
    @State private var loggedTask: Task<Void, Never>?
    @State private var loggedUndoTask: Task<Void, Never>?
    @State private var logCount = 0
    @State private var showingScanner = false
    @State private var pendingCode: String?
    @State private var lookupState: BarcodeLookupState?
    @State private var lookupTask: Task<Void, Never>?
    @FocusState private var searchFocused: Bool

    private enum AddFoodSheet: Identifiable {
        case portion(Food, FoodAmount?)
        case communityFood(Food)
        case quickAdd(barcode: String?)
        case describe
        case customFood(prefill: FoodDraft?, foodID: String?, notice: String?)

        var id: String {
            switch self {
            case .portion(let food, _): "portion-\(food.id)"
            case .communityFood(let food): "communityFood-\(food.id)"
            case .quickAdd(let barcode): "quickAdd-\(barcode ?? "none")"
            case .describe: "describe"
            case .customFood(_, let foodID, _): "customFood-\(foodID ?? "new")"
            }
        }
    }

    private enum BarcodeLookupState: Equatable {
        case loading(String)
        case notFound(String)
        case offline(String)
    }

    init(model: AppModel, day: Date, meal: Meal, onLogged: (([FoodEntry]) -> Void)? = nil) {
        self.model = model
        self.day = day
        self.onLogged = onLogged
        _viewModel = State(initialValue: AddFoodViewModel(model: model, day: day, meal: meal))
    }

    var body: some View {
        @Bindable var vm = viewModel
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                header
                MealChipPicker(meal: $vm.meal)
                searchField
                quietActions
                if let entry = viewModel.loggedEntry {
                    loggedUndoRow(entry)
                }
                if let message = viewModel.errorMessage {
                    errorText(message)
                }
                if let lookupState {
                    barcodeCard(lookupState)
                }
                content
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.s)
            .padding(.bottom, Theme.Spacing.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.background.ignoresSafeArea())
        .sheetStyle()
        .task {
            await model.loadFoods()
            viewModel.reloadListsIfNeeded()
        }
        .onAppear {
            viewModel.reloadListsIfNeeded()
        }
        .onChange(of: model.foodCacheRevision) { _, _ in
            viewModel.reloadListsIfNeeded()
        }
        .onChange(of: viewModel.query) { _, _ in
            clearLookup()
        }
        .onDisappear {
            loggedTask?.cancel()
            loggedUndoTask?.cancel()
            lookupTask?.cancel()
        }
        .sheet(item: $sheet, onDismiss: handleSheetDismiss) { item in
            sheetContent(item)
        }
        .fullScreenCover(isPresented: $showingScanner, onDismiss: handleScannerDismiss) {
            BarcodeScannerView { code in
                pendingCode = code
                showingScanner = false
            }
        }
        .sensoryFeedback(.success, trigger: logCount)
        .motion(viewModel.loggedFoodID)
    }

    // MARK: Pieces

    private var header: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                SectionLabel("Log food")
                Text("Add food")
                    .font(Fonts.display(size: 32, relativeTo: .title))
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.textPrimary)
            }
            Spacer(minLength: 0)
            Button("Cancel") {
                dismiss()
            }
            .scaledFont(size: 15, weight: .semibold)
            .foregroundStyle(Theme.textSecondary)
            .frame(minWidth: 44, minHeight: 44)
            .buttonStyle(.plain)
        }
    }

    private var searchField: some View {
        HStack(spacing: Theme.Spacing.s) {
            Image(systemName: "magnifyingglass")
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Theme.textSecondary)
                .accessibilityHidden(true)
            TextField("Search foods", text: $viewModel.query)
                .scaledFont(size: 16, weight: .medium)
                .foregroundStyle(Theme.textPrimary)
                .focused($searchFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .accessibilityLabel(Text("Search foods"))
            if !viewModel.query.isEmpty {
                Button {
                    viewModel.query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .scaledFont(size: 17, weight: .semibold)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Clear search"))
            }
        }
        .padding(.horizontal, Theme.Spacing.l)
        .frame(minHeight: 52)
        .cardSurface(elevated: false)
    }

    private var quietActions: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Theme.Spacing.s) {
                quietButton("Scan barcode", systemImage: "barcode.viewfinder") {
                    clearLookup()
                    showingScanner = true
                }
                if model.canDescribeMeals {
                    quietButton("Describe it", systemImage: "text.bubble") {
                        clearLookup()
                        sheet = .describe
                    }
                }
                quietButton("Quick add", systemImage: "plus.circle") {
                    clearLookup()
                    sheet = .quickAdd(barcode: nil)
                }
                quietButton("Create a food", systemImage: "square.and.pencil") {
                    clearLookup()
                    sheet = .customFood(prefill: nil, foodID: nil, notice: nil)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func loggedUndoRow(_ entry: FoodEntry) -> some View {
        HStack(spacing: Theme.Spacing.s) {
            Text("Logged \(entry.name)")
                .scaledFont(size: 14, weight: .medium)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: Theme.Spacing.s)
            Button("Undo") {
                undoLogged()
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

    private func quietButton(_ title: LocalizedStringKey, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.xs) {
                Image(systemName: systemImage)
                    .scaledFont(size: 13, weight: .semibold)
                Text(title)
                    .scaledFont(size: 14, weight: .semibold)
            }
            .foregroundStyle(Theme.textPrimary)
            .padding(.horizontal, Theme.Spacing.l)
            .frame(minHeight: 44)
            .background(Capsule().fill(Theme.surface))
            .overlay(Capsule().stroke(Theme.surfaceBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func errorText(_ message: String) -> some View {
        Text(verbatim: message)
            .scaledFont(size: 14, weight: .medium)
            .foregroundStyle(Theme.accentText)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Barcode lookup

    @ViewBuilder private func barcodeCard(_ state: BarcodeLookupState) -> some View {
        switch state {
        case .loading:
            HStack(spacing: Theme.Spacing.s) {
                ProgressView()
                Text("Looking up barcode...")
                    .scaledFont(size: 15, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, Theme.Spacing.l)
            .accessibilityElement(children: .combine)
        case .notFound(let code):
            statusCard(
                title: "Not in the database yet",
                message: "Add it from the label, or quick add it now."
            ) {
                cardButton("Create a food") {
                    lookupState = nil
                    sheet = .customFood(prefill: nil, foodID: "barcode:\(code)", notice: nil)
                }
                cardButton("Quick add") {
                    lookupState = nil
                    sheet = .quickAdd(barcode: code)
                }
            }
        case .offline(let code):
            statusCard(
                title: "Can't look this up offline",
                message: "Check your connection and try again, or use quick add."
            ) {
                cardButton("Try again") {
                    lookup(code)
                }
                cardButton("Quick add") {
                    lookupState = nil
                    sheet = .quickAdd(barcode: nil)
                }
            }
        }
    }

    private func statusCard<Actions: View>(
        title: LocalizedStringKey,
        message: LocalizedStringKey,
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(title)
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
            Text(message)
                .scaledFont(size: 14, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Theme.Spacing.s) {
                actions()
            }
            .padding(.top, Theme.Spacing.xs)
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(elevated: false)
    }

    private func cardButton(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .scaledFont(size: 14, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .padding(.horizontal, Theme.Spacing.l)
                .frame(minHeight: 44)
                .background(Capsule().fill(Theme.background))
                .overlay(Capsule().stroke(Theme.surfaceBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        if !viewModel.trimmedQuery.isEmpty {
            if model.foodLoadFailed && viewModel.results.isEmpty {
                loadFailedState
            } else if !model.foodsAreReady {
                loadingState
            } else if viewModel.results.isEmpty {
                noMatchState
            } else {
                resultsCard
            }
        } else {
            browseContent
        }
    }

    @ViewBuilder private var browseContent: some View {
        if !viewModel.favorites.isEmpty {
            SectionLabel("Favorites")
            card {
                rows(viewModel.favorites) { food in
                    foodRow(
                        food,
                        amount: food.defaultAmount,
                        showsPlus: true,
                        onTap: { choose(food) },
                        onPlus: { quickLog(food, amount: food.defaultAmount) }
                    )
                }
            }
        }
        if !viewModel.recents.isEmpty {
            SectionLabel("Recents")
            card {
                rows(viewModel.recents) { recent in
                    foodRow(
                        recent.food,
                        amount: recent.amount,
                        showsPlus: true,
                        onTap: { choose(recent.food, amount: recent.amount) },
                        onPlus: { quickLog(recent.food, amount: recent.amount) }
                    )
                }
            }
        }
        if viewModel.favorites.isEmpty && viewModel.recents.isEmpty {
            if model.foodLoadFailed {
                loadFailedState
            } else if model.foodsAreReady {
                Text("Search for a food to log it. Favorites and recents show up here.")
                    .scaledFont(size: 15, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Theme.Spacing.xs)
            } else {
                loadingState
            }
        }
    }

    private var resultsCard: some View {
        card {
            rows(viewModel.results) { food in
                foodRow(
                    food,
                    amount: food.defaultAmount,
                    showsPlus: false,
                    onTap: { choose(food) },
                    onPlus: {}
                )
            }
        }
    }

    private var loadingState: some View {
        HStack(spacing: Theme.Spacing.s) {
            ProgressView()
            Text("Loading foods...")
                .scaledFont(size: 15, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Theme.Spacing.l)
        .accessibilityElement(children: .combine)
    }

    private var noMatchState: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text("No match for “\(viewModel.trimmedQuery)”")
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Try another word, or add it yourself.")
                .scaledFont(size: 14, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                clearLookup()
                sheet = .customFood(prefill: nil, foodID: nil, notice: nil)
            } label: {
                Text("Create a food")
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.top, Theme.Spacing.xs)
    }

    private var loadFailedState: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text("Foods didn't load")
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text("The food list isn't available right now. Try again.")
                .scaledFont(size: 14, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                retryFoods()
            } label: {
                Text("Try again")
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.top, Theme.Spacing.xs)
    }

    // MARK: Rows

    private func rows<Item: Identifiable>(
        _ items: [Item],
        @ViewBuilder row: @escaping (Item) -> some View
    ) -> some View where Item.ID == String {
        ForEach(items) { item in
            row(item)
            if item.id != items.last?.id {
                divider
            }
        }
    }

    private var divider: some View {
        HairlineDivider()
            .padding(.leading, Theme.Spacing.l)
    }

    private func foodRow(
        _ food: Food,
        amount: FoodAmount,
        showsPlus: Bool,
        onTap: @escaping () -> Void,
        onPlus: @escaping () -> Void
    ) -> some View {
        HStack(spacing: Theme.Spacing.s) {
            Button(action: onTap) {
                HStack(spacing: Theme.Spacing.s) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: food.name)
                            .scaledFont(size: 15, weight: .semibold)
                            .foregroundStyle(Theme.textPrimary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(verbatim: FoodText.brandAndSource(brand: food.brand, source: food.displaySource))
                            .scaledFont(size: 13, weight: .regular)
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(verbatim: FoodText.amountText(amount))
                            .scaledFont(size: 13, weight: .regular)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Spacer(minLength: Theme.Spacing.s)
                    Text(verbatim: FoodText.caloriesText(food.nutrients(for: amount).kcal))
                        .scaledFont(size: 15, weight: .semibold)
                        .foregroundStyle(Theme.textPrimary)
                        .monospacedDigit()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if showsPlus {
                if viewModel.loggedFoodID == food.id {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark")
                            .bounceSymbol(value: viewModel.loggedFoodID == food.id)
                            .accessibilityHidden(true)
                        Text("Logged")
                    }
                    .scaledFont(size: 13, weight: .semibold)
                    .foregroundStyle(Theme.positive)
                    .frame(minHeight: 44)
                    .fixedSize()
                    .transition(.opacity)
                } else {
                    Button(action: onPlus) {
                        Image(systemName: "plus")
                            .scaledFont(size: 15, weight: .bold)
                            .foregroundStyle(Theme.accentText)
                            .accessibilityHidden(true)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(Theme.background))
                            .overlay(Circle().stroke(Theme.surfaceBorder, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Log \(food.name)"))
                }
            } else {
                Image(systemName: "chevron.right")
                    .scaledFont(size: 13, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.trailing, Theme.Spacing.s)
                    .accessibilityHidden(true)
            }
        }
        .padding(.leading, Theme.Spacing.l)
        .padding(.trailing, showsPlus ? Theme.Spacing.s : 0)
        .padding(.vertical, Theme.Spacing.s)
        .frame(minHeight: 56)
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .cardSurface()
    }

    // MARK: Actions

    private func clearLookup() {
        lookupTask?.cancel()
        lookupTask = nil
        lookupState = nil
        pendingCode = nil
    }

    /// Opens the portion sheet for a food, starting at its last portion or natural unit.
    private func choose(_ food: Food, amount: FoodAmount? = nil) {
        clearLookup()
        sheet = .portion(food, amount)
    }

    private func quickLog(_ food: Food, amount: FoodAmount) {
        clearLookup()
        guard viewModel.loggedFoodID != food.id else { return }
        guard viewModel.quickLog(food, amount: amount) else { return }
        logCount += 1
        let id = food.id
        loggedTask?.cancel()
        loggedTask = Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled, viewModel.loggedFoodID == id else { return }
            viewModel.loggedFoodID = nil
        }
        guard let entryID = viewModel.loggedEntry?.id else { return }
        loggedUndoTask?.cancel()
        loggedUndoTask = Task {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled, viewModel.loggedEntry?.id == entryID else { return }
            viewModel.clearLoggedUndo()
        }
    }

    private func undoLogged() {
        loggedUndoTask?.cancel()
        if viewModel.undoLastLog() {
            loggedTask?.cancel()
        }
    }

    private func retryFoods() {
        viewModel.errorMessage = nil
        Task {
            await model.retryLoadFoods()
            viewModel.reloadListsIfNeeded()
            viewModel.retrySearch()
        }
    }

    private func handleLogged(_ entries: [FoodEntry]) {
        guard !entries.isEmpty else { return }
        onLogged?(entries)
        dismiss()
    }

    private func handleSheetDismiss() {
        guard let food = afterCustomFood else { return }
        afterCustomFood = nil
        sheet = .portion(food, nil)
    }

    private func handleScannerDismiss() {
        guard let code = pendingCode else { return }
        pendingCode = nil
        lookup(code)
    }

    /// Looks up a normalised barcode once and opens the right next step.
    private func lookup(_ code: String) {
        lookupTask?.cancel()
        viewModel.errorMessage = nil
        lookupState = .loading(code)
        lookupTask = Task {
            do {
                let result = try await model.food(barcode: code)
                guard !Task.isCancelled else { return }
                switch result {
                case .found(let food):
                    lookupState = nil
                    if isCommunityFood(food) {
                        sheet = .communityFood(food)
                    } else {
                        sheet = .portion(food, nil)
                    }
                case .incomplete(let draft):
                    lookupState = nil
                    sheet = .customFood(
                        prefill: draft, foodID: draft.id,
                        notice: String(localized: "Some values are missing. Check the label.")
                    )
                case .notFound:
                    lookupState = .notFound(code)
                }
            } catch {
                guard !Task.isCancelled else { return }
                lookupState = .offline(code)
            }
        }
    }

    /// A shared food isn't saved at lookup, while an Open Food Facts food is saved right away.
    private func isCommunityFood(_ food: Food) -> Bool {
        guard case .community = food.displaySource else { return false }
        return !model.savedFoods.contains { $0.food.id == food.id }
    }

    @ViewBuilder private func sheetContent(_ item: AddFoodSheet) -> some View {
        switch item {
        case .portion(let food, let amount):
            PortionSheet(
                food: food, day: day, meal: viewModel.meal,
                initialAmount: amount ?? model.lastLoggedAmount(for: food),
                onLogged: { handleLogged([$0]) }
            )
            .environment(model)
        case .communityFood(let food):
            SharedFoodSheet(
                food: food, day: day, meal: viewModel.meal,
                onLogged: { handleLogged($0) }
            )
            .environment(model)
        case .quickAdd(let barcode):
            QuickAddSheet(
                day: day, meal: viewModel.meal, barcode: barcode,
                onLogged: { handleLogged([$0]) }
            )
            .environment(model)
        case .describe:
            DescribeMealSheet(
                model: model, day: day, meal: viewModel.meal,
                onLogged: { handleLogged($0) }
            )
        case .customFood(let prefill, let foodID, let notice):
            CustomFoodSheet(
                day: day, meal: viewModel.meal, prefill: prefill, foodID: foodID, notice: notice
            ) { food in
                afterCustomFood = food
                sheet = nil
            }
            .environment(model)
        }
    }
}

/// The four meal chips shared by Add food and the portion sheet.
struct MealChipPicker: View {
    @Binding var meal: Meal

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Meal")
            HStack(spacing: Theme.Spacing.xs) {
                ForEach(Meal.allCases, id: \.self) { option in
                    let selected = meal == option
                    Button {
                        meal = option
                    } label: {
                        Text(LocalizedStringKey(option.title))
                            .scaledFont(size: 14, weight: .semibold)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .foregroundStyle(selected ? Theme.onAccent : Theme.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Capsule().fill(selected ? Theme.accent : Theme.surface))
                            .overlay(
                                Capsule().stroke(selected ? Color.clear : Theme.surfaceBorder, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .bounceSymbol(value: selected)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: meal)
    }
}

#Preview("Light") {
    if let model = PreviewData.modelWithFood() {
        AddFoodView(day: .now, meal: .lunch)
            .environment(model)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = PreviewData.modelWithFood() {
        AddFoodView(day: .now, meal: .dinner)
            .environment(model)
            .preferredColorScheme(.dark)
    }
}
