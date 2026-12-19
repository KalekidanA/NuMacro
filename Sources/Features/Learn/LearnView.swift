// Sources/Features/Learn/LearnView.swift — Learn: the 12 short lessons, progress and the coach-mode offer.
//
// 1. Objective: pick a short lesson and see how much has been read so far.
// 2. Most important: the lesson list in order with read marks, and the next lesson to open.
// 3. Primary action: tapping a lesson. The coach-mode offer is quiet and can be ignored.
// 4. Removed: points, streaks and locked lessons; every lesson is open from the start.
// 5. Feedback: a bar and count show lessons read, and a finished lesson marks itself right away.
import NuMacroKit
import SwiftUI

struct LearnView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var initialLessonID: String?
    @State private var path: [String] = []
    @State private var seeded = false
    @State private var suggestionDismissed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var badgeSize: CGFloat = 28

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    if let suggestion = model.coachModeSuggestion, !suggestionDismissed {
                        suggestionCard(suggestion)
                    }
                    progressSection
                    if model.lessons.isEmpty {
                        Text(verbatim: LearnText.lessonsUnavailable)
                            .scaledFont(size: 15, weight: .medium)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        ForEach(Array(model.lessons.enumerated()), id: \.element.id) { index, lesson in
                            NavigationLink(value: lesson.id) {
                                lessonRow(lesson, number: index + 1)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.vertical, Theme.Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(Text(verbatim: LearnText.listTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(LocalizedStringKey(LearnText.done)) {
                        dismiss()
                    }
                    .scaledFont(size: 16, weight: .semibold)
                    .foregroundStyle(Theme.accentText)
                }
            }
            .navigationDestination(for: String.self) { id in
                if let lesson = model.lesson(id) {
                    LessonView(lesson: lesson)
                }
            }
            .onAppear {
                guard !seeded else { return }
                seeded = true
                if let initialLessonID, model.lesson(initialLessonID) != nil {
                    path = [initialLessonID]
                }
            }
        }
        .sheetStyle()
    }

    // MARK: Progress

    private var progressSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel(LocalizedStringKey(LearnText.progressSection))
            Text(verbatim: LearnText.progressText(read: model.readLessonCount, total: model.lessons.count))
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .contentTransition(reduceMotion ? .identity : .numericText())
                .motion(model.readLessonCount)
            let total = model.lessons.count
            ProgressBar(progress: total > 0 ? Double(model.readLessonCount) / Double(total) : 0)
            if total > 0, model.readLessonCount == total {
                Text(verbatim: LearnText.allRead)
                    .scaledFont(size: 13, weight: .regular)
                    .foregroundStyle(Theme.positive)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .accessibilityElement(children: .combine)
    }

    private func lessonRow(_ lesson: Lesson, number: Int) -> some View {
        let read = model.isLessonRead(lesson.id)
        return HStack(alignment: .top, spacing: Theme.Spacing.m) {
            Group {
                if read {
                    Image(systemName: "checkmark.circle.fill")
                        .scaledFont(size: 22, weight: .semibold)
                        .foregroundStyle(Theme.positive)
                        .bounceSymbol(value: read)
                        .transition(Motion.transition(reduceMotion: reduceMotion))
                } else {
                    Text(verbatim: "\(number)")
                        .scaledFont(size: 14, weight: .bold)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: badgeSize, height: badgeSize)
                        .background(Circle().fill(Theme.track))
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(verbatim: lesson.title)
                    .scaledFont(size: 16, weight: .semibold)
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: LearnText.lessonSubtitle(read: read, checkCount: lesson.checks.count))
                    .scaledFont(size: 13, weight: .regular)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: Theme.Spacing.s)
            Image(systemName: "chevron.right")
                .scaledFont(size: 13, weight: .semibold)
                .foregroundStyle(Theme.textSecondary)
                .accessibilityHidden(true)
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .cardSurface()
        .contentShape(Rectangle())
        .motion(read)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Opens this lesson"))
    }

    // MARK: Coach mode offer

    private func suggestionCard(_ mode: CoachMode) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionLabel(LocalizedStringKey(LearnText.coachSection))
            Text(verbatim: LearnText.suggestionTitle(mode))
                .scaledFont(size: 17, weight: .semibold)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: LearnText.suggestionDetail(mode))
                .scaledFont(size: 14, weight: .regular)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack {
                    suggestionButtons(mode)
                }
                VStack(alignment: .leading, spacing: 0) {
                    suggestionButtons(mode)
                }
            }
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func suggestionButtons(_ mode: CoachMode) -> some View {
        Button {
            model.acceptCoachModeSuggestion()
            suggestionDismissed = true
        } label: {
            Text(verbatim: LearnText.suggestionAction(mode))
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(Theme.accentText)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        Spacer(minLength: Theme.Spacing.s)
        Button {
            suggestionDismissed = true
        } label: {
            Text(verbatim: LearnText.notNow)
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(Theme.textSecondary)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview("Light") {
    if let model = PreviewData.model() {
        LearnView()
            .environment(model)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = PreviewData.model() {
        LearnView()
            .environment(model)
            .preferredColorScheme(.dark)
    }
}
