// Sources/Features/Settings/PrivacyView.swift — shared foods opt-in: what is sent and what stays public.
//
// 1. Objective: decide whether NuMacro can share and look up foods with other NuMacro users.
// 2. Most important: the shared foods switch and what turning it off changes.
// 3. Primary action: the switch itself; everything else is plain explanation.
// 4. Removed: legal wording and network details; the Terms cover the legal side.
// 5. Feedback: the switch applies and saves at once, and the note under it follows the switch.
import NuMacroKit
import SwiftUI

struct PrivacyView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                switchCard(isOn: $model.sharedFoodsOptIn, optIn: model.sharedFoodsOptIn)
                infoCard(title: SharedFoodText.privacyWhatSentTitle, text: SharedFoodText.privacyWhatSent)
                infoCard(title: SharedFoodText.privacyPublicTitle, text: SharedFoodText.privacyPublic)
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.vertical, Theme.Spacing.l)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(Text(verbatim: SharedFoodText.privacyTitle))
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Pieces

    private func switchCard(isOn: Binding<Bool>, optIn: Bool) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionLabel(LocalizedStringKey(SharedFoodText.privacyTitle))
            Toggle(isOn: isOn) {
                Text(verbatim: SharedFoodText.privacySwitch)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
            }
            .tint(Theme.accent)
            .frame(minHeight: 44)
            Text(verbatim: optIn ? SharedFoodText.privacyOnNote : SharedFoodText.privacyOffNote)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private func infoCard(title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel(LocalizedStringKey(title))
            Text(verbatim: text)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
            .fill(Theme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Theme.surfaceBorder, lineWidth: 1)
            )
    }
}

#Preview("Light") {
    if let model = PreviewData.model() {
        NavigationStack {
            PrivacyView()
        }
        .environment(model)
        .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = PreviewData.model() {
        NavigationStack {
            PrivacyView()
        }
        .environment(model)
        .preferredColorScheme(.dark)
    }
}
