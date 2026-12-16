// Sources/App/RootView.swift — the tab bar.
import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            Tab("Today", systemImage: "sun.max") {
                TodayView()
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
