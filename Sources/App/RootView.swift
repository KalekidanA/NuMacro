// Sources/App/RootView.swift — shows onboarding until a profile exists, then the tab bar.
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var selectedTab: AppTab = .today

    private enum AppTab: Hashable {
        case today, train, eat, progress
    }

    var body: some View {
        if model.loadFailed {
            DataErrorView()
        } else if !model.isLoaded {
            ProgressView()
                .tint(Theme.accent)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.background.ignoresSafeArea())
        } else if model.profile == nil {
            OnboardingFlow()
        } else {
            TabView(selection: $selectedTab) {
                Tab("Today", systemImage: "sun.max", value: AppTab.today) {
                    TodayView(
                        onStartWorkout: { selectedTab = .train },
                        onLogFood: { selectedTab = .eat }
                    )
                }
                Tab("Train", systemImage: "dumbbell", value: AppTab.train) {
                    TrainView()
                }
                Tab("Eat", systemImage: "fork.knife", value: AppTab.eat) {
                    EatView()
                }
                Tab("Progress", systemImage: "chart.line.uptrend.xyaxis", value: AppTab.progress) {
                    ProgressTab()
                }
            }
            .animation(Motion.snappy, value: selectedTab)
        }
    }
}

#Preview {
    if let model = PreviewData.model() {
        RootView()
            .environment(model)
    }
}
