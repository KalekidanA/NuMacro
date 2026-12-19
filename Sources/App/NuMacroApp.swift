// Sources/App/NuMacroApp.swift — app entry point. Registers fonts, opens the database and starts Apple Health sync.
import OSLog
import SwiftUI

@main
struct NuMacroApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("appearance") private var appearance = AppearanceSetting.system.rawValue
    /// nil when saved data can't be opened.
    @State private var model: AppModel?

    init() {
        Fonts.register()
        do {
            let model = try AppModel(
                container: AppSchema.makeContainer(), health: HealthService(), lookup: OpenFoodFactsClient(),
                loadsInBackground: true
            )
            _model = State(initialValue: model)
            // Started here, not in a view, so it also runs when Health wakes the app in the background.
            // Saved data loads after the first frame, then Apple Health sync starts.
            Task {
                await model.prepare()
                await model.start()
            }
        } catch {
            Logger(subsystem: "com.upbeamtech.numacro", category: "app")
                .fault("Could not open saved data: \(error.localizedDescription)")
            _model = State(initialValue: nil)
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let model {
                    RootView()
                        .environment(model)
                } else {
                    DataErrorView()
                }
            }
            .preferredColorScheme(AppearanceSetting(rawValue: appearance)?.colorScheme)
        }
        .onChange(of: scenePhase) { _, phase in
            guard let model else { return }
            switch phase {
            case .active:
                Task {
                    await model.syncWeights()
                    await model.appDidBecomeActive()
                }
            case .background:
                Task { await model.appDidEnterBackground() }
            default:
                break
            }
        }
    }
}
