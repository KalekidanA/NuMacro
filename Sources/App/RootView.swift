// Sources/App/RootView.swift — shows onboarding until a profile exists, then the tab bar.
import NuMacroKit
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var selectedTab: AppTab = .today
    @State private var showingAddFood = false
    @State private var showingWorkout = false
    @State private var workoutStartFailed = false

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
                        onStartWorkout: startWorkoutFromToday,
                        onLogFood: { showingAddFood = true }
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
            .sheet(isPresented: $showingAddFood) {
                AddFoodView(day: .now, meal: Meal.suggested(at: .now, calendar: model.calendar))
                    .environment(model)
            }
            .fullScreenCover(isPresented: $showingWorkout) {
                WorkoutView()
                    .environment(model)
            }
            .alert("Couldn't start your workout", isPresented: $workoutStartFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Please try again.")
            }
        }
    }

    /// Starts the next workout (or continues the running one) and opens the logger straight away.
    private func startWorkoutFromToday() {
        do {
            if model.activeWorkout == nil {
                try model.startWorkout(now: .now)
            }
        } catch {
            workoutStartFailed = true
            return
        }
        guard model.activeWorkout != nil else { return }
        showingWorkout = true
    }
}

#Preview {
    if let model = PreviewData.model() {
        RootView()
            .environment(model)
    }
}
