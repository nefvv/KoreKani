import SwiftUI

/// What the launch produced: a started model, or the reason it could not start.
enum AppLaunch {
    case ready(AppModel)
    case failed(String)

    /// Loads the content and the store and runs launch reconciliation (R3.7) before the first
    /// screen exists.
    @MainActor static func start() -> AppLaunch {
        do {
            let model = try AppModel.live()
            model.start()
            return .ready(model)
        } catch {
            return .failed(String(describing: error))
        }
    }
}

@main
struct KoreKaniApp: App {
    @State private var launch = AppLaunch.start()

    var body: some Scene {
        WindowGroup {
            switch launch {
            case .ready(let model):
                RootView().environment(model)
            case .failed(let detail):
                LaunchFailureView(detail: detail)
            }
        }
    }
}
