// Sources/Features/Today/TodayView.swift — Today tab: design-system components with live weigh-in data.
// 1. Objective: see where things stand today and take the next step.
// 2. Most important: trend weight and Apple Health connection state.
// 3. Primary action: connect Apple Health, or refresh weigh-ins once connected.
// 4. Removed: navigation chrome and extra detail; one hero, three tiles, one action.
// 5. Feedback: tiles update with synced weigh-ins; an alert explains a failed connection.
import NuMacroKit
import SwiftUI

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var connectFailed = false

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.xl) {
                HeroHeader(
                    title: "Today",
                    subtitle: "Your body, your plan, one clear next step.",
                    badge: "NuMacro"
                )
                VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                    SectionLabel("Your numbers")
                    StatTile(label: "Trend weight", value: weightValue, unit: weightUnit, caption: weightCaption)
                    StatTile(label: "Weigh-ins", value: "\(model.samples.count)", caption: weighInsCaption)
                    StatTile(
                        label: "Apple Health",
                        value: healthValue,
                        caption: healthCaption,
                        valueColor: model.healthStatus == .connected ? Theme.positive : Theme.textPrimary
                    )
                }
                .padding(.horizontal, Theme.Spacing.xl)

                PrimaryButton(primaryTitle, systemImage: primaryIcon, action: primaryAction)
                    .disabled(model.healthStatus == .unavailable)
                    .padding(.horizontal, Theme.Spacing.xl)
                    .opacity(model.healthStatus == .unavailable ? 0.5 : 1)
            }
            .padding(.bottom, Theme.Spacing.xxl)
        }
        .background(Theme.background.ignoresSafeArea())
        .alert("Apple Health didn't connect", isPresented: $connectFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Nothing was changed. You can try again now or later.")
        }
    }

    // MARK: Values

    private var weightValue: String {
        guard let kg = model.currentWeightKg else { return "—" }
        return kg.formatted(.number.precision(.fractionLength(1)))
    }

    private var weightUnit: String? {
        model.currentWeightKg == nil ? nil : String(localized: "kg")
    }

    private var weightCaption: LocalizedStringKey {
        if let latest = model.samples.last {
            "Latest weigh-in \(latest.date.formatted(date: .abbreviated, time: .omitted))"
        } else {
            "Log a weigh-in or connect Apple Health to start."
        }
    }

    private var weighInsCaption: LocalizedStringKey {
        model.samples.isEmpty ? "No weigh-ins yet." : "Synced from this app and Apple Health."
    }

    private var healthValue: String {
        switch model.healthStatus {
        case .unavailable: String(localized: "Off")
        case .notConnected: String(localized: "Off")
        case .connected: String(localized: "On")
        }
    }

    private var healthCaption: LocalizedStringKey {
        switch model.healthStatus {
        case .unavailable: "Apple Health isn't available on this device."
        case .notConnected: "Connect to pull in your smart scale weigh-ins."
        case .connected: "Your weigh-ins sync on their own."
        }
    }

    private var primaryTitle: LocalizedStringKey {
        model.healthStatus == .connected ? "Sync weigh-ins" : "Connect Apple Health"
    }

    private var primaryIcon: String {
        model.healthStatus == .connected ? "arrow.clockwise" : "heart.fill"
    }

    private func primaryAction() {
        switch model.healthStatus {
        case .unavailable:
            break
        case .notConnected:
            Task {
                do {
                    try await model.connectHealth()
                } catch {
                    connectFailed = true
                }
            }
        case .connected:
            Task { await model.syncWeights() }
        }
    }
}

#Preview("Light") {
    if let model = PreviewData.model() {
        TodayView()
            .environment(model)
            .preferredColorScheme(.light)
    }
}

#Preview("Dark") {
    if let model = PreviewData.model() {
        TodayView()
            .environment(model)
            .preferredColorScheme(.dark)
    }
}
