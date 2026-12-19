// Sources/Features/Onboarding/OnboardingProgressStore.swift — saves an unfinished onboarding draft and step so the app resumes where it left off.
import Foundation

/// Stores the answers and current step of an unfinished onboarding as JSON in `UserDefaults`.
/// Cleared when onboarding finishes and by Delete all data.
struct OnboardingProgressStore {
    /// The `UserDefaults` key holding the saved draft and step.
    static let progressKey = "onboardingProgress"
    /// Store backed by `UserDefaults.standard`, used by the onboarding flow.
    static var standard: OnboardingProgressStore { OnboardingProgressStore(defaults: .standard) }

    struct Progress: Equatable {
        var draft: OnboardingDraft
        var step: OnboardingStep
    }

    private struct Snapshot: Codable {
        var draft: OnboardingDraft
        var step: Int
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    /// The saved answers and step, or nil when there is nothing usable saved.
    func load() -> Progress? {
        guard let data = defaults.data(forKey: Self.progressKey),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data),
              let step = OnboardingStep(rawValue: snapshot.step) else { return nil }
        return Progress(draft: snapshot.draft, step: step)
    }

    /// Saves the answers and step after each change.
    func save(draft: OnboardingDraft, step: OnboardingStep) {
        guard let data = try? JSONEncoder().encode(Snapshot(draft: draft, step: step.rawValue)) else { return }
        defaults.set(data, forKey: Self.progressKey)
    }

    /// Removes the saved progress.
    func clear() {
        defaults.removeObject(forKey: Self.progressKey)
    }
}
