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
