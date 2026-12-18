// Sources/Features/Settings/AboutView.swift — About: Terms of Use, how NuMacro calculates, version and the short note.
//
// 1. Objective: read the Terms and understand how the numbers are worked out.
// 2. Most important: Terms of Use and How NuMacro calculates.
// 3. Primary action: none; both rows open a quiet detail screen or sheet.
// 4. Removed: legal boilerplate in the main app; the Terms carry the legal weight.
// 5. Feedback: the Terms open in a sheet with a Done button; the formulas open in a pushed screen.
import NuMacroKit
import SwiftUI

struct AboutView: View {
    @State private var showingTerms = false

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                VStack(spacing: 0) {
                    Button {
                        showingTerms = true
                    } label: {
                        aboutRow(icon: "doc.text", title: "Terms of Use", trailingChevron: false)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(Text("Opens the full terms as a sheet."))

                    Divider()
                        .background(Theme.surfaceBorder)

                    NavigationLink {
                        HowItWorksView()
                    } label: {
                        aboutRow(icon: "function", title: "How NuMacro calculates", trailingChevron: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(Text("Opens the formulas and sources."))
                }
                .padding(.horizontal, Theme.Spacing.l)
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

                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    Text("Food and branded food data: USDA FoodData Central.")
                        .scaledFont(size: 13, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                    Text("Packaged food data: [Open Food Facts](https://openfoodfacts.org), under the Open Database License (ODbL).")
                        .scaledFont(size: 13, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                        .tint(Theme.accentText)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("A barcode scan sends only the barcode number to Open Food Facts.")
                        .scaledFont(size: 13, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("NuMacro gives science-based estimates to help you plan your training and nutrition. It isn't medical advice, so check with your doctor if you have a health condition.")
                        .scaledFont(size: 13, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Version \(version)")
                        .scaledFont(size: 13, weight: .medium)
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(.horizontal, Theme.Spacing.xs)
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.vertical, Theme.Spacing.l)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(Text("About"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingTerms) {
            TermsSheet()
        }
    }

    private func aboutRow(icon: String, title: LocalizedStringKey, trailingChevron: Bool) -> some View {
        HStack(spacing: Theme.Spacing.m) {
            Image(systemName: icon)
                .scaledFont(size: 17, weight: .semibold)
                .foregroundStyle(Theme.accentText)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(title)
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: Theme.Spacing.s)
            Image(systemName: trailingChevron ? "chevron.right" : "arrow.up.right")
                .scaledFont(size: 13, weight: .semibold)
                .foregroundStyle(Theme.textSecondary)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }
}

// MARK: Preview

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
        startDate: now
    )
    try? model.completeOnboarding(profile, termsVersion: "1.0", now: now)
    return model
}

#Preview("Light") {
    if let model = previewModel() {
        NavigationStack {
            AboutView()
        }
        .environment(model)
        .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = previewModel() {
        NavigationStack {
            AboutView()
        }
        .environment(model)
        .preferredColorScheme(.dark)
    }
}
