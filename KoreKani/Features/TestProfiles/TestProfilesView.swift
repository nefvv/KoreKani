#if DEBUG
import SwiftUI

/// The list of test profiles, pushed from the DEBUG menu. Choosing one switches the app in place.
struct TestProfilesView: View {
    @Environment(\.restartApp) private var restartApp
    @State private var active = TestProfileLaunch.selected

    var body: some View {
        Form {
            Section {
                ForEach(TestProfile.allCases) { profile in
                    Button {
                        choose(profile)
                    } label: {
                        row(profile)
                    }
                    .accessibilityIdentifier("testProfile-\(profile.rawValue)")
                }
            } footer: {
                Text("testprofiles.footer", tableName: "TestProfiles")
            }.themedRows()
            Section {
                if let active {
                    Button {
                        choose(active)
                    } label: {
                        Text("testprofiles.reload", tableName: "TestProfiles")
                    }
                    Button(role: .destructive) {
                        TestProfileLaunch.select(nil)
                        self.active = nil
                        restartApp()
                    } label: {
                        Text("testprofiles.reset", tableName: "TestProfiles")
                    }
                }
            }.themedRows()
        }
        .navigationTitle(Text("testprofiles.title", tableName: "TestProfiles"))
    }

    private func row(_ profile: TestProfile) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(profile.title).foregroundStyle(.primary)
                Text(profile.summary).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            if active == profile {
                Image(systemName: "checkmark").foregroundStyle(.tint)
            }
        }
    }

    private func choose(_ profile: TestProfile) {
        TestProfileLaunch.select(profile)
        active = profile
        restartApp()
    }
}

#Preview {
    NavigationStack { TestProfilesView() }
}
#endif
