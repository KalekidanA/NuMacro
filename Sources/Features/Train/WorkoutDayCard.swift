// Sources/Features/Train/WorkoutDayCard.swift — card with one workout day's exercises, optionally collapsed.
import SwiftUI

struct WorkoutDayCard: View {
    struct Row: Identifiable, Equatable {
        let id: String
        let name: String
        let detail: String
    }

    let title: String
    var subtitle: String?
    /// Built only when the card shows its rows, so collapsed days cost nothing.
    private let rowsProvider: () -> [Row]
    var isCollapsible = false
    var onOpen: ((String) -> Void)?
    var onSwap: ((String) -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isExpanded = false

    init(
        title: String,
        subtitle: String? = nil,
        rows: [Row],
        isCollapsible: Bool = false,
        onOpen: ((String) -> Void)? = nil,
        onSwap: ((String) -> Void)? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        rowsProvider = { rows }
        self.isCollapsible = isCollapsible
        self.onOpen = onOpen
        self.onSwap = onSwap
    }

    init(
        title: String,
        subtitle: String? = nil,
        rowsProvider: @escaping () -> [Row],
        isCollapsible: Bool = true,
        onOpen: ((String) -> Void)? = nil,
        onSwap: ((String) -> Void)? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.rowsProvider = rowsProvider
        self.isCollapsible = isCollapsible
        self.onOpen = onOpen
        self.onSwap = onSwap
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if isCollapsible {
                Button(action: toggleExpanded) {
                    header
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(title))
                .accessibilityValue(Text(isExpanded ? "Expanded" : "Collapsed"))
                if isExpanded {
                    separator
                    exerciseRows
                        .transition(Motion.transition(reduceMotion: reduceMotion))
                }
            } else {
                header
                separator
                exerciseRows
            }
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.cardLarge, style: .continuous)
                .fill(Theme.surface)
                .shadow(color: Theme.cardShadow, radius: 2, x: 0, y: 1)
                .shadow(color: Theme.cardShadow, radius: 20, x: 0, y: 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.cardLarge, style: .continuous)
                .stroke(Theme.surfaceBorder, lineWidth: 1)
        )
    }

    private var header: some View {
        HStack(spacing: Theme.Spacing.m) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(title)
                    .scaledFont(size: 17, weight: .bold)
                    .foregroundStyle(Theme.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .scaledFont(size: 13, weight: .regular)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            Spacer(minLength: Theme.Spacing.s)
            if isCollapsible {
                Image(systemName: "chevron.down")
                    .scaledFont(size: 13, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    .animation(Motion.resolved(Motion.snappy, reduceMotion: reduceMotion), value: isExpanded)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    private var separator: some View {
        Rectangle()
            .fill(Theme.surfaceBorder)
            .frame(height: 1)
            .padding(.vertical, Theme.Spacing.m)
    }

    @ViewBuilder private var exerciseRows: some View {
        let rows = rowsProvider()
        if rows.isEmpty {
            Text("No exercises planned for this day.")
                .scaledFont(size: 14, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            VStack(spacing: Theme.Spacing.m) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    rowView(row)
                    if index < rows.count - 1 {
                        Rectangle()
                            .fill(Theme.surfaceBorder)
                            .frame(height: 1)
                    }
                }
            }
        }
    }

    @ViewBuilder private func rowView(_ row: Row) -> some View {
        HStack(spacing: Theme.Spacing.xs) {
            if let onOpen {
                Button {
                    onOpen(row.id)
                } label: {
                    rowContent(row)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(row.name))
                .accessibilityValue(Text(row.detail))
                .accessibilityHint(Text("Opens exercise details."))
            } else {
                rowContent(row)
            }
            if let onSwap {
                Button {
                    onSwap(row.id)
                } label: {
                    Image(systemName: "arrow.left.arrow.right")
                        .scaledFont(size: 13, weight: .semibold)
                        .foregroundStyle(Theme.accentText)
                        .frame(width: 32, height: 32)
                        .background(Theme.track, in: Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Swap \(row.name)"))
            }
        }
    }

    private func rowContent(_ row: Row) -> some View {
        HStack(spacing: Theme.Spacing.m) {
            ExerciseImage(exerciseID: row.id, kind: .icon, cornerRadius: 12)
                .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(row.name)
                    .scaledFont(size: 16, weight: .semibold)
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.leading)
                Text(row.detail)
                    .scaledFont(size: 14, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: Theme.Spacing.s)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func toggleExpanded() {
        Motion.run(Motion.snappy, reduceMotion: reduceMotion) {
            isExpanded.toggle()
        }
    }
}

#Preview("Light") {
    VStack(spacing: Theme.Spacing.l) {
        WorkoutDayCard(
            title: "Upper A",
            subtitle: "2 exercises",
            rows: [
                .init(id: "barbell-bench-press", name: "Barbell bench press", detail: "3 × 8 reps · 60 kg"),
                .init(id: "dumbbell-row", name: "Dumbbell row", detail: "3 × 10 reps · 20 kg")
            ],
            onOpen: { _ in },
            onSwap: { _ in }
        )
        WorkoutDayCard(
            title: "Lower A",
            subtitle: "2 exercises",
            rows: [
                .init(id: "barbell-back-squat", name: "Barbell back squat", detail: "3 × 8 reps · 60 kg")
            ],
            isCollapsible: true
        )
    }
    .padding(Theme.Spacing.xl)
    .background(Theme.background)
    .preferredColorScheme(.light)
}

#Preview("Dark") {
    WorkoutDayCard(
        title: "Upper A",
        subtitle: "2 exercises",
        rows: [
            .init(id: "barbell-bench-press", name: "Barbell bench press", detail: "3 × 8 reps · 60 kg"),
            .init(id: "dumbbell-row", name: "Dumbbell row", detail: "3 × 10 reps · 20 kg")
        ],
        onOpen: { _ in },
        onSwap: { _ in }
    )
    .padding(Theme.Spacing.xl)
    .background(Theme.background)
    .preferredColorScheme(.dark)
}
