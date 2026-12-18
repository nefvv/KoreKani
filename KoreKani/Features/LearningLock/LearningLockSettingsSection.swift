import SwiftUI

/// The "Lern-Sperre" section of Settings (R21.1). Switching on and off, the start time and the
/// password all go through `LockPasswordSheet`, so none of them changes without the password.
struct LearningLockSettingsSection: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL
    @State private var sheet: LockSheetKind?
    /// Set when the lock was just switched on; the guide opens once the password sheet is gone.
    @State private var guidePending = false
    @State private var showsGuide = false

    var body: some View {
        Section {
            Toggle(isOn: Binding(
                get: { model.settings.lockEnabled },
                set: { sheet = $0 ? .setUp : .disable }
            )) {
                Text("learninglock.settings.toggle", tableName: "LearningLock")
            }
            .accessibilityIdentifier("lock-toggle")
            .sheet(item: $sheet, onDismiss: openGuideIfPending) { kind in
                LockPasswordSheet(kind: kind, startTime: model.lockStartTime)
                    .appEnvironment(model)
            }
            .onChange(of: model.settings.lockEnabled) { wasOn, isOn in
                if !wasOn, isOn { guidePending = true }
            }
            if model.settings.lockEnabled {
                Button { sheet = .changeStart } label: {
                    LabeledContent {
                        Text(model.lockStartTime.formatted(date: .omitted, time: .shortened))
                    } label: {
                        Text("learninglock.settings.start", tableName: "LearningLock")
                    }
                }
                .foregroundStyle(theme.text)
                Button { sheet = .changePassword } label: {
                    Text("learninglock.settings.password", tableName: "LearningLock")
                }
                LabeledContent {
                    Text(model.lockEmergencyCountThisWeek.formatted())
                } label: {
                    Text("learninglock.settings.emergencyCount", tableName: "LearningLock")
                }
                .accessibilityElement(children: .combine)
            }
            NavigationLink {
                LearningLockGuideView()
            } label: {
                Text("learninglock.settings.guide", tableName: "LearningLock")
            }
            .sheet(isPresented: $showsGuide) {
                NavigationStack {
                    LearningLockGuideView()
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button { showsGuide = false } label: { Text("common.done") }
                                    .accessibilityIdentifier("lock-guide-done")
                            }
                        }
                }
                .appEnvironment(model)
            }
            Button {
                if let url = SystemSettings.shortcutsAppURL { openURL(url) }
            } label: {
                Label {
                    Text("learninglock.settings.open", tableName: "LearningLock")
                } icon: {
                    Image(systemName: "arrow.up.forward.app")
                }
            }
        } header: {
            Text("learninglock.settings.header", tableName: "LearningLock").themedSecondary()
        } footer: {
            Text("learninglock.settings.footer", tableName: "LearningLock").themedSecondary()
        }.themedRows()
    }
}

extension LearningLockSettingsSection {
    /// Right after the lock was switched on, lead straight into the Kurzbefehle setup.
    fileprivate func openGuideIfPending() {
        guard guidePending else { return }
        guidePending = false
        showsGuide = true
    }
}

/// The setup guide of R21.5: a numbered list and the button that opens Kurzbefehle.
struct LearningLockGuideView: View {
    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL

    private static let steps: [LocalizedStringResource] = [
        LocalizedStringResource("learninglock.guide.step1", table: "LearningLock"),
        LocalizedStringResource("learninglock.guide.step2", table: "LearningLock"),
        LocalizedStringResource("learninglock.guide.step3", table: "LearningLock"),
        LocalizedStringResource("learninglock.guide.step4", table: "LearningLock"),
        LocalizedStringResource("learninglock.guide.step5", table: "LearningLock"),
        LocalizedStringResource("learninglock.guide.step6", table: "LearningLock"),
        LocalizedStringResource("learninglock.guide.step7", table: "LearningLock"),
        LocalizedStringResource("learninglock.guide.step8", table: "LearningLock"),
    ]

    var body: some View {
        Form {
            Section {
                Text("learninglock.guide.intro", tableName: "LearningLock")
            }.themedRows()
            Section {
                ForEach(Array(Self.steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(verbatim: "\(index + 1).")
                            .monospacedDigit()
                            .foregroundStyle(theme.secondaryText)
                        Text(step)
                    }
                    .accessibilityElement(children: .combine)
                }
            } footer: {
                Text("learninglock.guide.missing", tableName: "LearningLock").themedSecondary()
            }.themedRows()
            Section {
                Button {
                    if let url = SystemSettings.shortcutsAppURL { openURL(url) }
                } label: {
                    Label {
                        Text("learninglock.settings.open", tableName: "LearningLock")
                    } icon: {
                        Image(systemName: "arrow.up.forward.app")
                    }
                }
            }.themedRows()
        }
        .themedList()
        .navigationTitle(Text("learninglock.guide.title", tableName: "LearningLock"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

#if DEBUG
#Preview("Off") {
    NavigationStack { Form { LearningLockSettingsSection() } }.environment(AppModel.firstLaunch)
}

#Preview("On, dark") {
    NavigationStack { Form { LearningLockSettingsSection() } }
        .environment(AppModel.lockOn)
        .preferredColorScheme(.dark)
}

#Preview("Guide, large text") {
    NavigationStack { LearningLockGuideView() }.dynamicTypeSize(.accessibility2)
}
#endif
