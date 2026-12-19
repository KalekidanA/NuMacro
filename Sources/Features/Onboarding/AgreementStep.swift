// Sources/Features/Onboarding/AgreementStep.swift — onboarding step 7: the short agreement and bundled Terms of Use.
import SwiftUI

/// One parsed line of the Terms document, with its markdown already built.
enum TermsBlock: Equatable {
    case title(String)
    case heading(String)
    case bullet(AttributedString)
    case paragraph(AttributedString)

    static func parse(_ lines: [String]) -> [TermsBlock] {
        lines.compactMap { line in
            if line.hasPrefix("# ") {
                return .title(String(line.dropFirst(2)))
            } else if line.hasPrefix("## ") {
                return .heading(String(line.dropFirst(3)))
            } else if line.hasPrefix("- ") {
                return .bullet(inlineMarkdown(String(line.dropFirst(2))))
            } else if line.trimmingCharacters(in: .whitespaces).isEmpty {
                return nil
            }
            return .paragraph(inlineMarkdown(line))
        }
    }

    static func inlineMarkdown(_ value: String) -> AttributedString {
        (try? AttributedString(markdown: value)) ?? AttributedString(value)
    }
}

/// The bundled Terms of Use file, its version line and parsed blocks. Read and parsed once.
enum TermsDocument {
    static let resourceName = "terms-of-use"

    static let text: String = loadText()

    private static func loadText() -> String {
        guard let url = Bundle.main.url(forResource: resourceName, withExtension: "md"),
              let content = try? String(contentsOf: url, encoding: .utf8),
              !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return String(localized: "The Terms of Use could not be loaded.")
        }
        return content
    }

    /// Reads the version from the "Version 1.0" line at the top of the file.
    static let version: String = versionLine(in: text)

    static func versionLine(in document: String) -> String {
        for line in document.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("Version ") else { continue }
            let number = trimmed.dropFirst("Version ".count).prefix { $0.isNumber || $0 == "." }
            if !number.isEmpty { return String(number) }
        }
        return "1.0"
    }

    /// The document parsed into styled blocks once for the sheet.
    static let blocks: [TermsBlock] = TermsBlock.parse(text.components(separatedBy: .newlines))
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
                TermsContent(blocks: TermsDocument.blocks)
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
    let blocks: [TermsBlock]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                row(block)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
    }

    @ViewBuilder private func row(_ block: TermsBlock) -> some View {
        switch block {
        case .title(let text):
            Text(text)
                .font(Fonts.display(size: 28, relativeTo: .title))
                .textCase(.uppercase)
                .foregroundStyle(Theme.textPrimary)
                .padding(.bottom, Theme.Spacing.xs)
        case .heading(let text):
            Text(text)
                .scaledFont(size: 17, weight: .bold)
                .foregroundStyle(Theme.textPrimary)
                .padding(.top, Theme.Spacing.s)
        case .bullet(let text):
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
                Text("•")
                    .scaledFont(size: 15, weight: .bold)
                    .foregroundStyle(Theme.textSecondary)
                Text(text)
                    .scaledFont(size: 15, weight: .regular)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .paragraph(let text):
            Text(text)
                .scaledFont(size: 15, weight: .regular)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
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
