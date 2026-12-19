// Sources/Features/Learn/LessonView.swift — one lesson: the short read, then its skill checks.
//
// 1. Objective: read a 2-minute lesson and check the idea with its questions.
// 2. Most important: the lesson text, then the check question.
// 3. Primary action: I've read this, then the check options, then the next check or Done.
// 4. Removed: timers, scores and pass marks; the reason explains after any answer.
// 5. Feedback: the read state saves right away, the chosen option is marked, and the reason appears.
import NuMacroKit
import SwiftUI

struct LessonView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let lesson: Lesson
    @State private var checkIndex = 0
    @State private var selected: Int?
    @State private var saveError: String?
    @State private var justMarkedRead = false
    @State private var isSaving = false

    private var units: UnitSystem { model.profile?.unitSystem ?? .regionDefault() }
    private var isRead: Bool { model.isLessonRead(lesson.id) }
    private var lessonNumber: Int {
        (model.lessons.firstIndex { $0.id == lesson.id } ?? 0) + 1
    }

    private func fill(_ text: String, targets: Targets?) -> String {
        LearnText.fill(
            text, proteinGrams: targets?.proteinGrams, calorieTarget: targets?.calories, units: units
        )
    }

    var body: some View {
        let targets = model.targets(on: .now)
        let paragraphs = fill(lesson.body, targets: targets).components(separatedBy: "\n\n")
        return ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    SectionLabel(LocalizedStringKey(LearnText.lessonNumber(current: lessonNumber, total: model.lessons.count)))
                    Text(verbatim: lesson.title)
                        .scaledFont(size: 28, weight: .bold)
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                    Text(verbatim: paragraph)
                        .scaledFont(size: 17, weight: .regular)
                        .foregroundStyle(Theme.textPrimary)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let saveError {
                    Text(verbatim: saveError)
                        .scaledFont(size: 14, weight: .medium)
                        .foregroundStyle(Theme.accentText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !isRead {
                    PrimaryButton(LocalizedStringKey(LearnText.readThis), systemImage: "checkmark") {
                        markRead()
                    }
                    .disabled(isSaving)
                    .opacity(isSaving ? 0.6 : 1)
                } else if !lesson.checks.isEmpty {
                    checkSection(targets: targets)
                }
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.vertical, Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(Text(verbatim: lesson.title))
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.success, trigger: justMarkedRead)
    }

    // MARK: Skill checks

    private func checkSection(targets: Targets?) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(alignment: .firstTextBaseline) {
                SectionLabel(LocalizedStringKey(LearnText.skillCheckLabel))
                Spacer(minLength: Theme.Spacing.s)
                Text(verbatim: LearnText.checkNumber(current: checkIndex + 1, total: lesson.checks.count))
                    .scaledFont(size: 12, weight: .semibold)
                    .foregroundStyle(Theme.textSecondary)
            }
            let check = lesson.checks[checkIndex]
            SkillCheckView(
                question: fill(check.question, targets: targets),
                options: check.options.map { fill($0, targets: targets) },
                reason: fill(check.reason, targets: targets),
                selected: selected,
                onSelect: { index in select(index, for: check) }
            )
            if selected != nil {
                if checkIndex < lesson.checks.count - 1 {
                    PrimaryButton(LocalizedStringKey(LearnText.nextCheck), systemImage: "arrow.right") {
                        checkIndex += 1
                        selected = nil
                    }
                } else {
                    PrimaryButton(LocalizedStringKey(LearnText.finishLesson), systemImage: "checkmark") {
                        dismiss()
                    }
                }
            }
        }
        .padding(.top, Theme.Spacing.s)
    }

    private func markRead() {
        guard !isSaving else { return }
        isSaving = true
        saveError = nil
        do {
            try model.markLessonRead(lesson.id)
            justMarkedRead.toggle()
        } catch {
            saveError = LearnText.saveError
        }
        isSaving = false
    }

    private func select(_ index: Int, for check: SkillCheck) {
        guard selected == nil else { return }
        saveError = nil
        selected = index
        do {
            try model.answer(check, in: lesson, optionIndex: index)
        } catch {
            saveError = LearnText.saveError
        }
    }
}
