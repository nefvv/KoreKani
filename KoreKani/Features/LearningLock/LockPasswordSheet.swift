import SwiftUI

/// The password prompts of the Lern-Sperre (R21.1, R21.4).
enum LockSheetKind: String, Identifiable, Sendable {
    /// Turning on: new password, entered twice.
    case setUp
    /// Turning off.
    case disable
    /// A new daily start time.
    case changeStart
    /// Current password, then a new one twice.
    case changePassword
    /// "Notfall-Entsperren" on Home.
    case emergency

    var id: String { rawValue }
}

/// Why a prompt did not go through; shown under the fields.
enum LockFormError: Equatable, Sendable {
    case tooShort
    case mismatch
    case wrongPassword
    case failed
}

/// What the learner typed into a password prompt, and what happens on "OK". Kept apart from the
/// view so the rules are unit-tested; the password checks themselves are `AppModel`'s.
struct LockPasswordForm {
    let kind: LockSheetKind
    var password = ""
    var repeated = ""
    var startTime: Date

    init(kind: LockSheetKind, startTime: Date) {
        self.kind = kind
        self.startTime = startTime
    }

    /// Whether the confirm button is enabled: every field of the prompt is filled.
    var isComplete: Bool {
        switch kind {
        case .setUp: !password.isEmpty && !repeated.isEmpty
        case .disable, .changeStart, .emergency: !password.isEmpty
        case .changePassword: !password.isEmpty && !repeated.isEmpty && !newPassword.isEmpty
        }
    }

    /// Only used by `.changePassword`, where `password` is the current one.
    var newPassword = ""

    /// Runs the action of the prompt. Returns nil on success.
    @MainActor func submit(on model: AppModel) -> LockFormError? {
        switch kind {
        case .setUp:
            guard password == repeated else { return .mismatch }
            return Self.error(of: model.enableLock(password: password))
        case .disable:
            return Self.error(of: model.disableLock(password: password))
        case .changeStart:
            return Self.error(of: model.setLockStart(minutes: model.lockMinutes(of: startTime), password: password))
        case .changePassword:
            guard newPassword == repeated else { return .mismatch }
            return Self.error(of: model.changeLockPassword(current: password, new: newPassword))
        case .emergency:
            return Self.error(of: model.emergencyUnlock(password: password))
        }
    }

    private static func error(of result: LockPasswordResult) -> LockFormError? {
        switch result {
        case .ok: nil
        case .wrongPassword: .wrongPassword
        case .tooShort: .tooShort
        case .failed: .failed
        }
    }
}

/// A sheet with the fields of one `LockSheetKind`. Dismisses itself on success.
struct LockPasswordSheet: View {
    let kind: LockSheetKind

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @State private var form: LockPasswordForm
    @State private var error: LockFormError?
    @FocusState private var focusedField: String?

    init(kind: LockSheetKind, startTime: Date) {
        self.kind = kind
        _form = State(initialValue: LockPasswordForm(kind: kind, startTime: startTime))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if kind == .changeStart {
                        DatePicker(selection: $form.startTime, displayedComponents: .hourAndMinute) {
                            Text("learninglock.settings.start", tableName: "LearningLock")
                        }
                    }
                    fields
                } footer: {
                    message
                }.themedRows()
                if let error {
                    Section {
                        Label {
                            errorText(error)
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill")
                        }
                        .foregroundStyle(theme.error)
                        .accessibilityIdentifier("lock-error")
                    }.themedRows()
                }
            }
            .themedList()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    title
                        .font(.headline)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Text("common.cancel") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button { submit() } label: { confirmLabel }
                        .disabled(!form.isComplete)
                        .accessibilityIdentifier("lock-submit")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear { if kind != .changeStart { focusedField = "lock-field-1" } }
    }

    // MARK: Fields

    @ViewBuilder private var fields: some View {
        switch kind {
        case .setUp:
            secure($form.password, label: Text("learninglock.field.password", tableName: "LearningLock"), id: "lock-field-1", type: .newPassword)
            secure($form.repeated, label: Text("learninglock.field.repeat", tableName: "LearningLock"), id: "lock-field-2", type: .newPassword)
        case .disable, .changeStart, .emergency:
            secure($form.password, label: Text("learninglock.field.password", tableName: "LearningLock"), id: "lock-field-1", type: .password)
        case .changePassword:
            secure($form.password, label: Text("learninglock.field.current", tableName: "LearningLock"), id: "lock-field-1", type: .password)
            secure($form.newPassword, label: Text("learninglock.field.new", tableName: "LearningLock"), id: "lock-field-2", type: .newPassword)
            secure($form.repeated, label: Text("learninglock.field.repeat", tableName: "LearningLock"), id: "lock-field-3", type: .newPassword)
        }
    }

    /// `type` tells iOS whether the field asks for the existing password or sets a new one
    /// (AutoFill, VoiceOver). Without associated domains iOS neither suggests nor saves passwords.
    private func secure(_ text: Binding<String>, label: Text, id: String, type: UITextContentType) -> some View {
        SecureField(text: text, prompt: label) { label }
            .textContentType(type)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .focused($focusedField, equals: id)
            .accessibilityIdentifier(id)
    }

    // MARK: Texts

    private var title: Text {
        switch kind {
        case .setUp: Text("learninglock.sheet.setup.title", tableName: "LearningLock")
        case .disable: Text("learninglock.sheet.disable.title", tableName: "LearningLock")
        case .changeStart: Text("learninglock.sheet.start.title", tableName: "LearningLock")
        case .changePassword: Text("learninglock.sheet.change.title", tableName: "LearningLock")
        case .emergency: Text("learninglock.sheet.emergency.title", tableName: "LearningLock")
        }
    }

    private var message: Text {
        switch kind {
        case .setUp: Text("learninglock.sheet.setup.message", tableName: "LearningLock")
        case .disable: Text("learninglock.sheet.disable.message", tableName: "LearningLock")
        case .changeStart: Text("learninglock.sheet.start.message", tableName: "LearningLock")
        case .changePassword: Text("learninglock.sheet.change.message", tableName: "LearningLock")
        case .emergency: Text("learninglock.sheet.emergency.message", tableName: "LearningLock")
        }
    }

    private var confirmLabel: Text {
        switch kind {
        case .setUp: Text("learninglock.sheet.setup.action", tableName: "LearningLock")
        case .disable: Text("learninglock.sheet.disable.action", tableName: "LearningLock")
        case .changeStart, .changePassword: Text("learninglock.sheet.save", tableName: "LearningLock")
        case .emergency: Text("learninglock.sheet.emergency.action", tableName: "LearningLock")
        }
    }

    private func errorText(_ error: LockFormError) -> Text {
        switch error {
        case .tooShort: Text("learninglock.error.tooShort", tableName: "LearningLock")
        case .mismatch: Text("learninglock.error.mismatch", tableName: "LearningLock")
        case .wrongPassword: Text("learninglock.error.wrong", tableName: "LearningLock")
        case .failed: Text("learninglock.error.failed", tableName: "LearningLock")
        }
    }

    private func submit() {
        if let failure = form.submit(on: model) {
            error = failure
        } else {
            dismiss()
        }
    }
}

#if DEBUG
#Preview("Set up") {
    Color.clear.sheet(isPresented: .constant(true)) {
        LockPasswordSheet(kind: .setUp, startTime: AppModel.previewDate).environment(AppModel.firstLaunch)
    }
}

#Preview("Emergency, dark") {
    Color.clear.sheet(isPresented: .constant(true)) {
        LockPasswordSheet(kind: .emergency, startTime: AppModel.previewDate).environment(AppModel.lockOn)
    }
    .preferredColorScheme(.dark)
}
#endif
