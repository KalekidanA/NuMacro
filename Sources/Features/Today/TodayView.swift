// Sources/Features/Today/TodayView.swift — Today tab: connect Apple Health and see the latest weigh-in.
import NuMacroKit
import SwiftUI

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var connectFailed = false

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Today")
                .alert("Apple Health didn't connect", isPresented: $connectFailed) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text("Nothing was changed. You can try again now or later.")
                }
        }
    }

    @ViewBuilder private var content: some View {
        if let latest = model.samples.last {
            ContentUnavailableView {
                Label(weightText(latest.kg), systemImage: "scalemass")
            } description: {
                Text("Latest weigh-in, \(latest.date.formatted(date: .abbreviated, time: .shortened))")
            }
        } else {
            ContentUnavailableView {
                Label("No weigh-ins yet", systemImage: "scalemass")
            } description: {
                emptyMessage
            } actions: {
                if model.healthStatus == .notConnected {
                    Button("Connect Apple Health", action: connect)
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                }
            }
        }
    }

    @ViewBuilder private var emptyMessage: some View {
        switch model.healthStatus {
        case .notConnected:
            Text("Connect Apple Health and your weigh-ins show up here on their own.")
        case .connected:
            Text("Step on your scale, or add a weight in the Health app. If nothing shows up, check that NuMacro can read your weight in Health, under your profile picture, Apps.")
        case .unavailable:
            Text("Apple Health isn't available on this device.")
        }
    }

    private func weightText(_ kg: Double) -> String {
        Measurement(value: kg, unit: UnitMass.kilograms).formatted(
            .measurement(width: .abbreviated, usage: .personWeight, numberFormatStyle: .number.precision(.fractionLength(1)))
        )
    }

    private func connect() {
        Task {
            do {
                try await model.connectHealth()
            } catch {
                connectFailed = true
            }
        }
    }
}

#Preview("Empty") {
    if let model = PreviewData.model() {
        TodayView()
            .environment(model)
    }
}

#Preview("Dark") {
    if let model = PreviewData.model() {
        TodayView()
            .environment(model)
            .preferredColorScheme(.dark)
    }
}
