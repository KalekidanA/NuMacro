// Sources/Features/Scans/ScanListView.swift — saved body scans, newest first, with Add scan and delete.
//
// 1. Objective: see the scans saved on this phone and add or remove one.
// 2. Most important: each scan's date and confirmed values, newest first.
// 3. Primary action: Add scan.
// 4. Removed: report files and photos; only the numbers are kept.
// 5. Feedback: a new scan appears at the top at once, and deleting asks first and updates the list.
import NuMacroKit
import SwiftUI

struct ScanListView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var showingAddScan = false
    @State private var scanToDelete: BodyScan?
    @State private var message: String?

    private var units: UnitSystem { model.profile?.unitSystem ?? .regionDefault() }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    PrimaryButton(LocalizedStringKey(ScanText.addScan), systemImage: "plus") {
                        message = nil
                        showingAddScan = true
                    }
                    if let message {
                        Text(verbatim: message)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.accentText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if model.scans.isEmpty {
                        Text(verbatim: ScanText.noScans)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, Theme.Spacing.s)
                    } else {
                        ForEach(model.scans) { scan in
                            scanCard(scan)
                        }
                    }
                }
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.vertical, Theme.Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(Text(verbatim: ScanText.listTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(LocalizedStringKey(ScanText.done)) {
                        dismiss()
                    }
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.accentText)
                }
            }
            .sheet(isPresented: $showingAddScan) {
                AddScanView()
                    .environment(model)
            }
            .confirmationDialog(
                LocalizedStringKey(ScanText.deleteTitle),
                isPresented: Binding(
                    get: { scanToDelete != nil },
                    set: { if !$0 { scanToDelete = nil } }
                ),
                titleVisibility: .visible,
                presenting: scanToDelete
            ) { scan in
                Button(role: .destructive) {
                    delete(scan)
                } label: {
                    Text(verbatim: ScanText.deleteScan)
                }
                Button(role: .cancel) {
                    scanToDelete = nil
                } label: {
                    Text("Cancel")
                }
            } message: { _ in
                Text(verbatim: ScanText.deleteMessage)
            }
        }
        .presentationDetents([.large])
        .presentationCornerRadius(Theme.Radius.sheet)
    }

    // MARK: Scan card

    private func scanCard(_ scan: BodyScan) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(alignment: .top, spacing: Theme.Spacing.s) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text(verbatim: ScanText.dateText(scan.date))
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(verbatim: ScanText.kindTitle(scan.kind))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: Theme.Spacing.s)
                Button {
                    scanToDelete = scan
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.accentText)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: ScanText.deleteScan))
                .accessibilityHint(Text("Asks before deleting this scan."))
            }
            ForEach(ScanText.fieldOrder, id: \.self) { field in
                if let value = ScanText.value(of: field, in: scan) {
                    HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
                        Text(verbatim: ScanText.fieldTitle(field))
                            .font(.system(size: 13, weight: .regular))
                            .foregroundStyle(Theme.textSecondary)
                        Spacer(minLength: Theme.Spacing.s)
                        Text(verbatim: ScanText.valueText(value, for: field, units: units))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                            .monospacedDigit()
                    }
                }
            }
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .scanListCard()
        .accessibilityElement(children: .contain)
    }

    private func delete(_ scan: BodyScan) {
        message = nil
        do {
            try model.deleteScan(scan)
        } catch {
            message = ScanText.deleteFailure
        }
        scanToDelete = nil
    }
}

private extension View {
    func scanListCard() -> some View {
        background(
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
}

// MARK: Previews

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
        ScanListView()
            .environment(model)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = previewModel() {
        ScanListView()
            .environment(model)
            .preferredColorScheme(.dark)
    }
}
