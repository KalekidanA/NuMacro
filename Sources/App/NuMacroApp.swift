// Sources/App/NuMacroApp.swift — app entry point. Opens the database and starts Apple Health sync.
import OSLog
import SwiftUI

@main
struct NuMacroApp: App {
    @Environment(\.scenePhase) private var scenePhase
    /// nil when saved data can't be opened.
    @State private var model: AppModel?

    init() {
        do {
            let model = try AppModel(container: AppSchema.makeContainer(), health: HealthService())
            _model = State(initialValue: model)
            // Started here, not in a view, so it also runs when Health wakes the app in the background.
            Task { await model.start() }
        } catch {
            Logger(subsystem: "com.upbeamtech.numacro", category: "app")
                .fault("Could not open saved data: \(error.localizedDescription)")
            _model = State(initialValue: nil)
        }
    }

    var body: some Scene {
        WindowGroup {
            if let model {
                RootView()
                    .environment(model)
            } else {
                DataErrorView()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active, let model else { return }
            Task { await model.syncWeights() }
        }
    }
}
