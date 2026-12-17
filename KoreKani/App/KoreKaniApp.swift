import AppIntents
import SwiftUI

/// What the launch produced: a started model, or the reason it could not start.
enum AppLaunch {
    case ready(AppModel)
    case failed(String)

    /// Loads the content and the store and runs launch reconciliation (R3.7) before the first
    /// screen exists.
    @MainActor static func start() -> AppLaunch {
        do {
            #if DEBUG
            let model = try TestProfileLaunch.selected.map { try TestProfileLaunch.makeModel($0) } ?? AppModel.live()
            #else
            let model = try AppModel.live()
            #endif
            model.start()
            LearningLockModelProvider.shared.model = model
            return .ready(model)
        } catch {
            return .failed(String(describing: error))
        }
    }
}

@main
struct KoreKaniApp: App {
    @State private var launch = AppLaunch.start()

    init() {
        // The Shortcuts action "Lern-Sperre aktiv?" finds the live model through this (design §15).
        let provider = LearningLockModelProvider.shared
        AppDependencyManager.shared.add(dependency: provider)
    }

    var body: some Scene {
        WindowGroup {
            switch launch {
            case .ready(let model):
                #if DEBUG
                RootView()
                    .appEnvironment(model)
                    .id(ObjectIdentifier(model))
                    .environment(\.restartApp) { launch = AppLaunch.start() }
                    .safeAreaInset(edge: .top, spacing: 0) { TestProfileBanner() }
                #else
                RootView().appEnvironment(model)
                #endif
            case .failed(let detail):
                LaunchFailureView(detail: detail)
            }
        }
    }
}
