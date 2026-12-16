// Sources/App/RootView.swift — shows onboarding until a profile exists, then the tab bar.
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.profile == nil {
            OnboardingFlow()
        } else {
            TabView {
                Tab("Today", systemImage: "sun.max") {
                    TodayView()
                }
                Tab("Progress", systemImage: "chart.line.uptrend.xyaxis") {
                    ProgressTab()
                }
            }
        }
    }
}

#Preview {
    if let model = PreviewData.model() {
        RootView()
            .environment(model)
    }
}
