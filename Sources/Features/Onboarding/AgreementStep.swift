// Sources/Features/Onboarding/AgreementStep.swift — onboarding step 7: the short agreement and bundled Terms of Use.
import SwiftUI

/// The bundled Terms of Use file and its version line.
enum TermsDocument {
    static let resourceName = "terms-of-use"

    static var text: String {
        guard let url = Bundle.main.url(forResource: resourceName, withExtension: "md"),
              let content = try? String(contentsOf: url, encoding: .utf8),
              !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return String(localized: "The Terms of Use could not be loaded.")
        }
        return content
    }

    /// Reads the version from the "Version 1.0" line at the top of the file.
    static var version: String {
        for line in text.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("Version ") else { continue }
            let number = trimmed.dropFirst("Version ".count).prefix { $0.isNumber || $0 == "." }
            if !number.isEmpty { return String(number) }
        }
        return "1.0"
    }
}

struct AgreementStep: View {
    @Binding var draft: OnboardingDraft
    @State private var showTerms = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            OnboardingStepHeader(
                title: "Before we start",
                subtitle: "One short note, then your plan is ready."
            )

            card
        }
        .sheet(isPresented: $showTerms) {
            TermsSheet()
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            Text("NuMacro gives science-based estimates to help you plan your training and nutrition. It isn't medical advice, so check with your doctor if you have a health condition.")
                .scaledFont(size: 16, weight: .medium)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Divider()
                .background(Theme.surfaceBorder)

            Button {
                showTerms = true
            } label: {
                HStack(spacing: Theme.Spacing.m) {
                    Image(systemName: "doc.text")
                        .scaledFont(size: 17, weight: .semibold)
                        .foregroundStyle(Theme.accentText)
                        .accessibilityHidden(true)
                    Text("Read the Terms of Use")
                        .scaledFont(size: 16, weight: .semibold)
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .scaledFont(size: 13, weight: .semibold)
                        .foregroundStyle(Theme.textSecondary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Read the Terms of Use"))
            .accessibilityHint(Text("Opens the full terms as a sheet."))

            Divider()
                .background(Theme.surfaceBorder)

            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Toggle(isOn: $draft.isAdult) {
                    Text("I'm 18 or older")
                        .scaledFont(size: 16, weight: .semibold)
                        .foregroundStyle(Theme.textPrimary)
                }
                .tint(Theme.accent)
                .frame(minHeight: 44)
                Text("Tapping I agree means you accept the Terms of Use.")
                    .scaledFont(size: 13, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.surface)
                .shadow(color: Theme.cardShadow, radius: 8, x: 0, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .stroke(Theme.surfaceBorder, lineWidth: 1)
        )
    }
}

struct TermsSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                TermsContent(text: TermsDocument.text)
                    .padding(Theme.Spacing.xl)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(Text("Terms of Use"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .scaledFont(size: 16, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                }
            }
        }
    }
}

private struct TermsContent: View {
    let text: String

    private var lines: [String] {
        text.components(separatedBy: .newlines)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                row(line)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
    }

    @ViewBuilder private func row(_ line: String) -> some View {
        if line.hasPrefix("# ") {
            Text(String(line.dropFirst(2)))
                .font(Fonts.display(size: 28, relativeTo: .title))
                .textCase(.uppercase)
                .foregroundStyle(Theme.textPrimary)
                .padding(.bottom, Theme.Spacing.xs)
        } else if line.hasPrefix("## ") {
            Text(String(line.dropFirst(3)))
                .scaledFont(size: 17, weight: .bold)
                .foregroundStyle(Theme.textPrimary)
                .padding(.top, Theme.Spacing.s)
        } else if line.hasPrefix("- ") {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
                Text("•")
                    .scaledFont(size: 15, weight: .bold)
                    .foregroundStyle(Theme.textSecondary)
                Text(inlineMarkdown(String(line.dropFirst(2))))
                    .scaledFont(size: 15, weight: .regular)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else if line.trimmingCharacters(in: .whitespaces).isEmpty {
            EmptyView()
        } else {
            Text(inlineMarkdown(line))
                .scaledFont(size: 15, weight: .regular)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func inlineMarkdown(_ value: String) -> AttributedString {
        (try? AttributedString(markdown: value)) ?? AttributedString(value)
    }
}

#Preview("Light") {
    @Previewable @State var draft = OnboardingDraft()
    ScrollView {
        AgreementStep(draft: $draft)
            .padding(Theme.Spacing.xl)
    }
    .background(Theme.background)
    .preferredColorScheme(.light)
}

#Preview("Dark") {
    @Previewable @State var draft = OnboardingDraft(isAdult: true)
    ScrollView {
        AgreementStep(draft: $draft)
            .padding(Theme.Spacing.xl)
    }
    .background(Theme.background)
    .preferredColorScheme(.dark)
}

#Preview("Terms sheet") {
    TermsSheet()
        .preferredColorScheme(.dark)
}
