import SwiftUI
import UniformTypeIdentifiers

/// "Sicherung" (R27): saves the progress as a file through the system's file picker (iCloud Drive
/// or "Auf meinem iPhone") and loads such a file again after a confirmation.
struct BackupSection: View {
    /// What happened last, shown as a row of the section.
    private enum Status: Equatable {
        case saved, loaded, saveFailed, unreadable, newerFormat, loadFailed

        var isError: Bool { self != .saved && self != .loaded }
    }

    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @State private var document: BackupDocument?
    @State private var isExporting = false
    @State private var isImporting = false
    /// Read and checked, waiting for "Ersetzen".
    @State private var pending: ProgressBackup?
    @State private var isConfirming = false
    @State private var isWorking = false
    @State private var status: Status?

    var body: some View {
        Section {
            // Exporter and importer sit on different views: on one view only the last one works.
            Button(action: save) { Text("settings.backup.save", tableName: "Settings") }
                .disabled(isWorking)
                .accessibilityIdentifier("backup-save")
                .fileExporter(isPresented: $isExporting, document: document, contentType: .json, defaultFilename: fileName, onCompletion: saved)
            Button { isImporting = true } label: { Text("settings.backup.load", tableName: "Settings") }
                .disabled(isWorking)
                .accessibilityIdentifier("backup-load")
                .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json], onCompletion: picked)
                .alert(Text("settings.backup.confirm.title", tableName: "Settings"), isPresented: $isConfirming, presenting: pending) { backup in
                    Button(role: .cancel) {} label: { Text("common.cancel") }
                    Button(role: .destructive) { load(backup) } label: { Text("settings.backup.confirm.replace", tableName: "Settings") }
                } message: { backup in
                    Text("settings.backup.confirm.message \(Self.dateText(backup.createdAt)) \(backup.learnedCount) \(model.learnedWordCount)", tableName: "Settings")
                }
            if isWorking {
                ProgressView().frame(maxWidth: .infinity)
            } else if let status {
                statusRow(status)
            }
        } header: {
            Text("settings.backup", tableName: "Settings").themedSecondary()
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                Text("settings.backup.footer", tableName: "Settings")
                if let last = model.settings.lastBackupAt {
                    Text("settings.backup.last \(Self.dateText(last))", tableName: "Settings")
                }
            }
            .themedSecondary()
        }.themedRows()
    }

    private func statusRow(_ status: Status) -> some View {
        Label {
            Text(text(status)).foregroundStyle(theme.text)
        } icon: {
            Image(systemName: status.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(status.isError ? theme.error : theme.success)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("backup-status")
    }

    private func text(_ status: Status) -> LocalizedStringResource {
        switch status {
        case .saved: LocalizedStringResource("settings.backup.saved", table: "Settings")
        case .loaded: LocalizedStringResource("settings.backup.loaded", table: "Settings")
        case .saveFailed: LocalizedStringResource("settings.backup.saveFailed", table: "Settings")
        case .unreadable: LocalizedStringResource("settings.backup.unreadable", table: "Settings")
        case .newerFormat: LocalizedStringResource("settings.backup.newerFormat", table: "Settings")
        case .loadFailed: LocalizedStringResource("settings.backup.loadFailed", table: "Settings")
        }
    }

    private static func dateText(_ date: Date) -> String {
        date.formatted(date: .abbreviated, time: .shortened)
    }

    /// "KoreKani-Sicherung-2026-12-27": sorts by date in the Files app.
    private var fileName: String {
        "KoreKani-Sicherung-" + model.now.formatted(Date.ISO8601FormatStyle(timeZone: model.calendar.timeZone).year().month().day())
    }

    // MARK: Actions

    private func save() {
        status = nil
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                let backup = try model.makeBackup()
                // Years of answers are some megabytes of JSON: encode off the main thread.
                document = BackupDocument(data: try await Task.detached { try backup.encoded() }.value)
                isExporting = true
            } catch {
                show(.saveFailed)
            }
        }
    }

    private func saved(_ result: Result<URL, any Error>) {
        document = nil
        switch result {
        case .success:
            model.recordBackupSaved()
            show(.saved)
        case .failure:
            show(.saveFailed)
        }
    }

    private func picked(_ result: Result<URL, any Error>) {
        status = nil
        guard case .success(let url) = result else { return show(.unreadable) }
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                pending = try await Task.detached { try BackupDocument.read(url) }.value
                isConfirming = true
            } catch {
                show(error as? ProgressBackup.ReadError == .newerFormat ? .newerFormat : .unreadable)
            }
        }
    }

    private func load(_ backup: ProgressBackup) {
        pending = nil
        isWorking = true
        Task {
            defer { isWorking = false }
            // Replacing years of answers takes some seconds on the main thread: let the spinner appear first.
            try? await Task.sleep(for: .milliseconds(100))
            do {
                try model.restore(backup)
                show(.loaded)
            } catch {
                show(.loadFailed)
            }
        }
    }

    private func show(_ new: Status) {
        status = new
        AccessibilityNotification.Announcement(String(localized: text(new))).post()
    }
}

/// The backup file for `fileExporter`.
struct BackupDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }

    /// Reads a picked file: needs its security scope, and a coordinated read also fetches a file that
    /// iCloud Drive has not downloaded yet.
    static func read(_ url: URL) throws -> ProgressBackup {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
        var data: Data?
        var failure: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, error: &failure) { data = try? Data(contentsOf: $0) }
        guard let data else { throw ProgressBackup.ReadError.unreadable }
        return try ProgressBackup.decoded(from: data)
    }
}

#if DEBUG
#Preview("Sicherung") {
    Form { BackupSection() }
        .themedList()
        .appEnvironment(AppModel.nothingDue)
}
#endif
