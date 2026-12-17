import SwiftUI

/// The Lern-Sperre card on Home (R21.4): what is left of the day's goal, with "Notfall-Entsperren";
/// "Tagesziel erreicht" once it is met. Shown by `HomeView` only while `model.lockGate` has
/// something to say (`LearningLockHomeCard.isVisible`).
struct LearningLockHomeCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @State private var showsEmergency = false

    /// Hidden when the lock is off, on vacation, or when there is nothing to learn.
    static func isVisible(_ gate: LockGate) -> Bool {
        gate.phase == .open || gate.phase == .goalMet
    }

    var body: some View {
        let gate = model.lockGate
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Label {
                    goalText(gate).font(.headline)
                } icon: {
                    Image(systemName: gate.goalMet ? "lock.open.fill" : "lock.fill").foregroundStyle(theme.tint)
                }
                .accessibilityAddTraits(.isHeader)
                if gate.phase == .open {
                    if gate.emergencyRunning, let until = model.settings.lockEmergencyUntil {
                        Text("learninglock.home.emergency.until \(until.formatted(date: .omitted, time: .shortened))", tableName: "LearningLock")
                            .font(.subheadline)
                            .foregroundStyle(theme.secondaryText)
                    } else {
                        Button { showsEmergency = true } label: {
                            Text("learninglock.home.emergency", tableName: "LearningLock")
                        }
                        .secondaryButtonStyle()
                        .accessibilityIdentifier("lock-emergency")
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .sheet(isPresented: $showsEmergency) {
            LockPasswordSheet(kind: .emergency, startTime: model.lockStartTime)
                .appEnvironment(model)
        }
    }

    private func goalText(_ gate: LockGate) -> Text {
        switch (gate.phase, gate.remaining) {
        case (.goalMet, _):
            Text("learninglock.home.met", tableName: "LearningLock")
        case (_, .reviews(let count)?):
            Text("learninglock.home.reviews \(count)", tableName: "LearningLock")
        default:
            Text("learninglock.home.lessons", tableName: "LearningLock")
        }
    }
}

#if DEBUG
#Preview("Reviews open") {
    ScrollView { LearningLockHomeCard().padding() }
        .background(Color(.systemGroupedBackground))
        .environment(AppModel.lockOn)
}

#Preview("Lessons open, dark, large text") {
    ScrollView { LearningLockHomeCard().padding() }
        .background(Color(.systemGroupedBackground))
        .environment(AppModel.lockOnLessons)
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility3)
}

#Preview("Goal met") {
    ScrollView { LearningLockHomeCard().padding() }
        .background(Color(.systemGroupedBackground))
        .environment(AppModel.lockGoalMet)
}

#Preview("Emergency running") {
    ScrollView { LearningLockHomeCard().padding() }
        .background(Color(.systemGroupedBackground))
        .environment(AppModel.lockEmergency)
}
#endif
