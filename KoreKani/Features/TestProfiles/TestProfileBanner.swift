#if DEBUG
import SwiftUI

/// A slim strip at the top of the app while a test profile runs, so it is never mistaken for real data.
struct TestProfileBanner: View {
    var body: some View {
        if let profile = TestProfileLaunch.selected {
            Text("testprofiles.banner \(String(localized: profile.title))", tableName: "TestProfiles")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 2)
                .background(Color.orange)
                .accessibilityIdentifier("testProfileBanner")
        } else {
            EmptyView()
        }
    }
}

#Preview {
    TestProfileBanner()
}
#endif
