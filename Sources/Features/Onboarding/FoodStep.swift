// Sources/Features/Onboarding/FoodStep.swift — onboarding step 6: diet, allergies and foods the user likes.
import NuMacroKit
import SwiftUI

extension DietTag {
    var title: String {
        switch self {
        case .vegetarian: String(localized: "Vegetarian")
        case .vegan: String(localized: "Vegan")
        case .pescatarian: String(localized: "Pescatarian")
        case .halal: String(localized: "Halal")
        case .kosher: String(localized: "Kosher")
        case .dairyFree: String(localized: "Dairy free")
        case .glutenFree: String(localized: "Gluten free")
        }
    }
}

extension Allergen {
    var title: String {
        switch self {
        case .peanut: String(localized: "Peanuts")
        case .treeNut: String(localized: "Tree nuts")
        case .dairy: String(localized: "Dairy")
        case .egg: String(localized: "Egg")
        case .soy: String(localized: "Soy")
        case .gluten: String(localized: "Gluten")
        case .fish: String(localized: "Fish")
        case .shellfish: String(localized: "Shellfish")
        case .sesame: String(localized: "Sesame")
        }
    }
}

struct FoodStep: View {
    @Binding var draft: OnboardingDraft
    @State private var newFood = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            OnboardingStepHeader(
                title: "Food",
                subtitle: "Tell us how you eat and what you enjoy. Meal ideas and your grocery list start from this."
            )

            WhyWeAsk("We leave out foods that don't fit your diet or allergies, and suggest meals built from foods you already like.")

            dietSection
            allergenSection
            likedFoodsSection
        }
    }

    private var dietSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Your diet")
            PillFlowLayout(spacing: Theme.Spacing.s) {
                ForEach(DietTag.allCases, id: \.self) { tag in
                    SelectablePill(title: LocalizedStringKey(tag.title), isSelected: draft.dietTags.contains(tag)) {
                        toggle(tag)
                    }
                }
            }
            Text("Pick every one that applies. Leave it blank if none.")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var allergenSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel("Allergies or foods to avoid")
            PillFlowLayout(spacing: Theme.Spacing.s) {
                ForEach(Allergen.allCases, id: \.self) { allergen in
                    SelectablePill(title: LocalizedStringKey(allergen.title), isSelected: draft.allergens.contains(allergen)) {
                        toggleAllergen(allergen)
                    }
                }
            }
            Text("We filter foods and meal ideas around these. Always check labels too.")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var likedFoodsSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel("Foods you like")
            HStack(spacing: Theme.Spacing.s) {
                TextField("For example Greek yogurt", text: $newFood)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit(addFood)
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(Theme.textPrimary)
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
                    .accessibilityLabel(Text("Add a food you like"))
                Button(action: addFood) {
                    Text("Add")
                        .font(.system(size: 15, weight: .heavy))
                        .tracking(0.6)
                        .textCase(.uppercase)
                        .foregroundStyle(Theme.accentText)
                        .padding(.horizontal, Theme.Spacing.l)
                        .frame(minHeight: 52)
                        .background(
                            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                                .fill(Theme.surface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                                .stroke(Theme.accent, lineWidth: 1.5)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(trimmedNewFood.isEmpty)
                .opacity(trimmedNewFood.isEmpty ? 0.5 : 1)
            }

            if draft.likedFoods.isEmpty {
                Text("Add a few foods you enjoy. Meal ideas will start from them, and you can add more later.")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                PillFlowLayout(spacing: Theme.Spacing.s) {
                    ForEach(draft.likedFoods, id: \.self) { food in
                        likedFoodChip(food)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func likedFoodChip(_ food: String) -> some View {
        Button {
            draft.likedFoods.removeAll { $0 == food }
        } label: {
            HStack(spacing: Theme.Spacing.xs) {
                Text(food)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Theme.accentText)
            }
            .padding(.horizontal, Theme.Spacing.l)
            .frame(minHeight: 44)
            .background(
                Capsule()
                    .fill(Theme.surface)
            )
            .overlay(
                Capsule()
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Remove \(food)"))
    }

    private var trimmedNewFood: String {
        newFood.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func addFood() {
        let food = trimmedNewFood
        guard !food.isEmpty else { return }
        if !draft.likedFoods.contains(where: { $0.caseInsensitiveCompare(food) == .orderedSame }) {
            draft.likedFoods.append(food)
        }
        newFood = ""
    }

    private func toggle(_ tag: DietTag) {
        if draft.dietTags.contains(tag) {
            draft.dietTags.remove(tag)
        } else {
            draft.dietTags.insert(tag)
        }
    }

    private func toggleAllergen(_ allergen: Allergen) {
        if draft.allergens.contains(allergen) {
            draft.allergens.remove(allergen)
        } else {
            draft.allergens.insert(allergen)
        }
    }
}

#Preview("Light") {
    @Previewable @State var draft = OnboardingDraft(
        dietTags: [.vegetarian],
        allergens: [.peanut],
        likedFoods: ["Greek yogurt", "Chicken breast", "Oats"]
    )
    ScrollView {
        FoodStep(draft: $draft)
            .padding(Theme.Spacing.xl)
    }
    .background(Theme.background)
    .preferredColorScheme(.light)
}

#Preview("Dark") {
    @Previewable @State var draft = OnboardingDraft()
    ScrollView {
        FoodStep(draft: $draft)
            .padding(Theme.Spacing.xl)
    }
    .background(Theme.background)
    .preferredColorScheme(.dark)
}
