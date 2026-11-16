import UIKit

/// Links into the iOS Settings app. Open them with `@Environment(\.openURL)`.
enum SystemSettings {
    /// This app's notification settings (R9.4: the button next to the "permission denied" hint).
    @MainActor static var notificationSettingsURL: URL {
        URL(string: UIApplication.openNotificationSettingsURLString) ?? appSettingsURL
    }

    /// This app's page in the iOS Settings app.
    @MainActor static var appSettingsURL: URL {
        // The constant is a valid URL string by contract.
        URL(string: UIApplication.openSettingsURLString)!
    }
}
