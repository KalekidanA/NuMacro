// Sources/Features/Scans/ConfirmScanView.swift — check and correct the values read from a body scan report before saving.
//
// 1. Objective: confirm or fix the numbers read from a report before they change the plan.
// 2. Most important: the scanned values in the user's units, what couldn't be read, and numbers that don't add up.
// 3. Primary action: Save scan, off until at least one key value is valid and the numbers agree.
// 4. Removed: the photo or PDF itself; only the confirmed numbers are kept.
// 5. Feedback: every row shows where its number came from, warnings update as the user types, and saving plays a haptic.
import NuMacroKit
import SwiftUI

struct ConfirmScanView: View {
    @Environment(AppModel.self) private var model
    let units: UnitSystem
    let onSaved: () -> Void

    @State private var texts: [ScanField: String]
    @State private var reported: Set<ScanField>
    @State private var workedOut: Set<ScanField>
    @State private var dropped: Set<ScanField>
    @State private var cleared: Set<ScanField> = []
    @State private var date: Date
    @State private var kind: ScanKind
    @State private var alsoLogsWeight = false
    @State private var saving = false
    @State private var message: String?
    @State private var savedCount = 0

    /// True when there was nothing to read, so the screen opens empty for typing.
    private let openedEmpty: Bool

    init(draft: ScanDraft, units: UnitSystem, onSaved: @escaping () -> Void) {
        self.units = units
        self.onSaved = onSaved
        var texts: [ScanField: String] = [:]
        var reported: Set<ScanField> = []
        for field in ScanText.fieldOrder {
            if let value = ScanText.value(of: field, in: draft) {
                texts[field] = ScanText.editableText(value, for: field, units: units)
                reported.insert(field)
            }
        }
        _texts = State(initialValue: texts)
        _reported = State(initialValue: reported)
        _workedOut = State(initialValue: draft.workedOut)
        _dropped = State(initialValue: ScanText.outOfRangeFields(in: draft.flags))
        let now = Date.now
        _date = State(initialValue: ScanText.saveDate(reportDate: draft.date ?? now, now: now, calendar: .current))
        _kind = State(initialValue: draft.kind)
        openedEmpty = !ScanText.fieldOrder.contains { ScanText.value(of: $0, in: draft) != nil }
    }

    var body: some View {
        let checked = checkedDraft
        let status = ScanFieldStatus(checked: checked, dropped: dropped)
        let canSaveNow = status.canSave && !saving
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                header
                if status.numbersDontAddUp {
                    warningLine
                }
                detailsCard
                fieldsCard(checked, outOfRange: status.outOfRange, highlighted: status.highlighted)
                if checked.weightKg != nil {
                    weightToggle
                }
                if let message {
                    Text(verbatim: message)
                        .scaledFont(size: 14, weight: .medium)
                        .foregroundStyle(Theme.accentText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                PrimaryButton(LocalizedStringKey(ScanText.saveScan), systemImage: "checkmark") {
                    save(checked)
                }
                .disabled(!canSaveNow)
                .opacity(canSaveNow ? 1 : 0.45)
                .accessibilityHint(Text("Saves this scan and updates your body fat."))
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.vertical, Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .sensoryFeedback(.success, trigger: savedCount)
    }

    // MARK: Header and warning

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(verbatim: openedEmpty ? ScanText.typeTheNumbers : ScanText.checkValues)
                .font(Fonts.display(size: 30, relativeTo: .title))
                .textCase(.uppercase)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: ScanText.bodyScanOnly)
                .scaledFont(size: 13, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var warningLine: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.s) {
            Image(systemName: "exclamationmark.triangle.fill")
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(Theme.accentText)
                .accessibilityHidden(true)
            Text(verbatim: ScanText.flagText(.numbersDontAddUp))
                .scaledFont(size: 14, weight: .semibold)
                .foregroundStyle(Theme.accentText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(Theme.accent.opacity(0.12))
        )
        .accessibilityElement(children: .combine)
    }

    // MARK: Details

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            HStack(spacing: Theme.Spacing.s) {
                Text(verbatim: ScanText.dateTitle)
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: Theme.Spacing.s)
                DatePicker(
                    LocalizedStringKey(ScanText.dateTitle),
                    selection: $date,
                    in: ...Date.now,
                    displayedComponents: .date
                )
                .labelsHidden()
                .datePickerStyle(.compact)
                .accessibilityLabel(Text(verbatim: ScanText.dateTitle))
            }
            HairlineDivider()
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Text(verbatim: ScanText.reportTypeTitle)
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(Theme.textPrimary)
                Picker(LocalizedStringKey(ScanText.reportTypeTitle), selection: $kind) {
                    ForEach(ScanKind.allCases, id: \.self) { item in
                        Text(verbatim: ScanText.kindTitle(item)).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel(Text(verbatim: ScanText.reportTypeTitle))
                .sensoryFeedback(.selection, trigger: kind)
            }
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    // MARK: Fields

    private func fieldsCard(_ checked: ScanDraft, outOfRange: Set<ScanField>, highlighted: Set<ScanField>) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(ScanText.fieldOrder.enumerated()), id: \.element) { index, field in
                if index > 0 {
                    HairlineDivider()
                }
                fieldRow(field, checked: checked, outOfRange: outOfRange, highlighted: highlighted.contains(field))
            }
        }
        .padding(.horizontal, Theme.Spacing.l)
        .padding(.vertical, Theme.Spacing.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private func fieldRow(
        _ field: ScanField,
        checked: ScanDraft,
        outOfRange: Set<ScanField>,
        highlighted: Bool
    ) -> some View {
        let title = ScanText.fieldTitle(field)
        let text = texts[field] ?? ""
        let showOutOfRange = outOfRange.contains(field)
        return VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
                Text(verbatim: title)
                    .scaledFont(size: 15, weight: .semibold)
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: Theme.Spacing.s)
                if let source = sourceLabel(for: field, checked: checked) {
                    Text(verbatim: source)
                        .scaledFont(size: 12, weight: .semibold)
                        .foregroundStyle(highlighted ? Theme.accentText : Theme.textSecondary)
                }
            }
            HStack(spacing: Theme.Spacing.s) {
                TextField(
                    "",
                    text: textBinding(for: field),
                    prompt: Text(verbatim: ScanText.placeholder)
                )
                .keyboardType(.decimalPad)
                .scaledFont(size: 17, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.trailing)
                .padding(.horizontal, Theme.Spacing.m)
                .frame(minHeight: 48)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .fill(highlighted ? Theme.accent.opacity(0.08) : Theme.background)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                        .stroke(highlighted ? Theme.accent : Theme.surfaceBorder, lineWidth: highlighted ? 1.5 : 1)
                )
                .accessibilityLabel(Text(verbatim: title))
                Text(verbatim: ScanText.fieldUnit(field, units: units))
                    .scaledFont(size: 14, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(minWidth: 28, alignment: .leading)
                Button {
                    clear(field)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .scaledFont(size: 20, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(text.isEmpty)
                .opacity(text.isEmpty ? 0 : 1)
                .accessibilityHidden(text.isEmpty)
                .accessibilityLabel(Text("Clear \(title)"))
            }
            if showOutOfRange {
                Text(verbatim: ScanText.flagText(.outOfRange(field)))
                    .scaledFont(size: 13, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, Theme.Spacing.m)
    }

    private var weightToggle: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Toggle(isOn: $alsoLogsWeight) {
                Text(verbatim: ScanText.alsoLogWeight)
                    .scaledFont(size: 16, weight: .semibold)
                    .foregroundStyle(Theme.textPrimary)
            }
            .tint(Theme.accent)
            Text(verbatim: ScanText.alsoLogWeightCaption)
                .scaledFont(size: 13, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    // MARK: Values and validation

    private var checkedDraft: ScanDraft {
        let raw = ScanDraft(
            date: date,
            kind: kind,
            weightKg: stored(.weight),
            bodyFatPercent: stored(.bodyFatPercent),
            leanMassKg: stored(.leanMass),
            fatMassKg: stored(.fatMass),
            skeletalMuscleKg: stored(.skeletalMuscle),
            visceralFat: stored(.visceralFat),
            restingEnergyKcal: stored(.restingEnergy),
            workedOut: workedOut
        )
        var result = ScanValidator.check(raw)
        // Clearing a worked-out body fat means the user doesn't want it; don't work it out again.
        if cleared.contains(.bodyFatPercent) {
            result.bodyFatPercent = nil
            result.workedOut.remove(.bodyFatPercent)
        }
        return result
    }

    private func stored(_ field: ScanField) -> Double? {
        ScanText.storedValue(fromText: texts[field] ?? "", for: field, units: units)
    }

    private func sourceLabel(for field: ScanField, checked: ScanDraft) -> String? {
        guard ScanText.value(of: field, in: checked) != nil else { return nil }
        if checked.workedOut.contains(field) {
            return ScanText.sourceText(workedOut: true)
        }
        if reported.contains(field) {
            return ScanText.sourceText(workedOut: false)
        }
        return nil
    }

    private func canSave(_ checked: ScanDraft) -> Bool {
        ScanText.hasRequiredValue(checked) && !checked.flags.contains(.numbersDontAddUp)
    }

    private func textBinding(for field: ScanField) -> Binding<String> {
        Binding(
            get: { texts[field] ?? "" },
            set: { newValue in
                texts[field] = newValue
                edited(field)
            }
        )
    }

    /// A user edit replaces whatever the report said for this field.
    private func edited(_ field: ScanField) {
        workedOut.remove(field)
        reported.remove(field)
        dropped.remove(field)
        cleared.remove(field)
    }

    private func clear(_ field: ScanField) {
        texts[field] = ""
        workedOut.remove(field)
        reported.remove(field)
        dropped.remove(field)
        cleared.insert(field)
    }

    // MARK: Saving

    private func save(_ checked: ScanDraft) {
        guard !saving, canSave(checked) else { return }
        let now = Date.now
        let scan = BodyScan(
            date: ScanText.saveDate(reportDate: date, now: now, calendar: model.calendar),
            kind: kind,
            weightKg: checked.weightKg,
            bodyFatPercent: checked.bodyFatPercent,
            leanMassKg: checked.leanMassKg,
            fatMassKg: checked.fatMassKg,
            skeletalMuscleKg: checked.skeletalMuscleKg,
            visceralFat: checked.visceralFat,
            restingEnergyKcal: checked.restingEnergyKcal,
            workedOutFields: checked.workedOut
        )
        saving = true
        message = nil
        Task {
            do {
                try await model.saveScan(scan, logWeight: alsoLogsWeight && checked.weightKg != nil, now: now)
                savedCount += 1
                onSaved()
            } catch {
                message = ScanText.saveFailure
            }
            saving = false
        }
    }
}

/// Flags and save eligibility derived once from the checked draft.
struct ScanFieldStatus: Equatable {
    let outOfRange: Set<ScanField>
    /// Fields to highlight on the confirm screen: worked-out values and ones that couldn't be read.
    let highlighted: Set<ScanField>
    let numbersDontAddUp: Bool
    let canSave: Bool

    init(checked: ScanDraft, dropped: Set<ScanField>) {
        let out = ScanText.outOfRangeFields(in: checked.flags).union(dropped)
        outOfRange = out
        highlighted = ScanText.fieldsToCheck(workedOut: checked.workedOut, outOfRange: out)
        numbersDontAddUp = checked.flags.contains(.numbersDontAddUp)
        canSave = ScanText.hasRequiredValue(checked) && !numbersDontAddUp
    }
}

// MARK: Previews

#Preview("Light") {
    if let model = PreviewData.model() {
        ScrollView {
            ConfirmScanView(
                draft: ScanDraft(
                    date: .now,
                    kind: .dexa,
                    weightKg: 80,
                    bodyFatPercent: 18.4,
                    leanMassKg: 65.3,
                    fatMassKg: 14.7
                ),
                units: .metric
            ) {}
        }
        .background(Theme.background)
        .environment(model)
        .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = PreviewData.model() {
        ScrollView {
            ConfirmScanView(
                draft: ScanDraft(date: .now, kind: .inBody, bodyFatPercent: 18.4, workedOut: [.bodyFatPercent]),
                units: .imperial
            ) {}
        }
        .background(Theme.background)
        .environment(model)
        .preferredColorScheme(.dark)
    }
}
