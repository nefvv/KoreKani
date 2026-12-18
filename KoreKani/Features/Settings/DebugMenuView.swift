#if DEBUG
import SwiftUI

/// One time-travel button of the debug menu (R12.1).
enum SettingsDebugTimeStep: CaseIterable, Sendable {
    case hour, eightHours, day, week

    var interval: TimeInterval {
        switch self {
        case .hour: 3600
        case .eightHours: 8 * 3600
        case .day: 86_400
        case .week: 7 * 86_400
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .hour: LocalizedStringResource("settings.debug.plus1h", table: "Settings")
        case .eightHours: LocalizedStringResource("settings.debug.plus8h", table: "Settings")
        case .day: LocalizedStringResource("settings.debug.plus1d", table: "Settings")
        case .week: LocalizedStringResource("settings.debug.plus7d", table: "Settings")
        }
    }

    /// The offset in whole hours, for the readout.
    static func hours(of offset: TimeInterval) -> Int { Int((offset / 3600).rounded()) }
}

/// The developer menu (T5.4, R12), pushed from the "Debug" section of `SettingsView`; DEBUG only.
struct DebugMenuView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @State private var pending: [String] = []

    var body: some View {
        Form {
            Section {
                NavigationLink {
                    TestProfilesView()
                } label: {
                    LabeledContent {
                        if let profile = TestProfileLaunch.selected {
                            Text(profile.title)
                        } else {
                            Text("testprofiles.activeNone", tableName: "TestProfiles")
                        }
                    } label: {
                        Text("testprofiles.title", tableName: "TestProfiles")
                    }
                }
            }.themedRows()
            Section {
                LabeledContent {
                    Text("settings.debug.offsetHours \(SettingsDebugTimeStep.hours(of: model.clockOffset))", tableName: "Settings")
                } label: {
                    Text("settings.debug.offset", tableName: "Settings")
                }
                LabeledContent {
                    Text(model.now.formatted(date: .abbreviated, time: .shortened))
                } label: {
                    Text("settings.debug.appTime", tableName: "Settings")
                }
                ForEach(SettingsDebugTimeStep.allCases, id: \.self) { step in
                    action { model.timeTravel(by: step.interval) } label: { Text(step.title) }
                }
                action { model.resetClock() } label: { Text("settings.debug.resetClock", tableName: "Settings") }
            } header: {
                Text("settings.debug.timeTravel", tableName: "Settings").themedSecondary()
            }.themedRows()
            Section {
                action { model.makeAllDue() } label: { Text("settings.debug.allDue", tableName: "Settings") }
                action { model.unlockNextLevel() } label: { Text("settings.debug.unlockNext", tableName: "Settings") }
                Button(role: .destructive) {
                    model.resetProgress()
                    Task { await reload() }
                } label: {
                    Text("settings.debug.reset", tableName: "Settings")
                }
            } header: {
                Text("settings.debug.progress", tableName: "Settings").themedSecondary()
            }.themedRows()
            Section {
                if pending.isEmpty {
                    Text("settings.debug.noPending", tableName: "Settings").foregroundStyle(theme.secondaryText)
                } else {
                    ForEach(pending, id: \.self) { Text(verbatim: $0).font(.footnote.monospaced()) }
                }
            } header: {
                Text("settings.debug.pending", tableName: "Settings").themedSecondary()
            }.themedRows()
        }
        .themedList()
        .navigationTitle(Text("settings.debug", tableName: "Settings"))
        .task { await reload() }
    }

    /// A button that runs a model action and then reloads the notification readout (T6.11).
    private func action(_ run: @escaping () -> Void, @ViewBuilder label: () -> some View) -> some View {
        Button {
            run()
            Task { await reload() }
        } label: {
            label()
        }
    }

    private func reload() async {
        pending = await model.reminders.pendingDescriptions()
    }
}

#Preview {
    NavigationStack { DebugMenuView() }.environment(AppModel.firstLaunch)
}

/// Time travelled, reminders on, with words due: the readout lists planned reminders (T6.11).
#Preview("Time travel with reminders") {
    let model = AppModel.reviewsAndLessons
    model.settings.remindersEnabled = true
    model.timeTravel(by: SettingsDebugTimeStep.day.interval)
    return NavigationStack { DebugMenuView() }.environment(model)
}
#endif
