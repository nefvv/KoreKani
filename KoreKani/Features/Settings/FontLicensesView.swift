import SwiftUI

/// R22.6: the bundled font families, each opening its SIL Open Font License text.
struct FontLicensesView: View {

    private var fonts: [KoreanFont] { KoreanFont.allCases.filter { $0.familyName != nil } }

    var body: some View {
        List {
            Section {
                ForEach(fonts) { font in
                    NavigationLink {
                        FontLicenseTextView(font: font)
                    } label: {
                        Text(verbatim: font.familyName ?? "")
                    }
                }
            } footer: {
                Text("settings.fontlicenses.footer", tableName: "Settings").themedSecondary()
            }.themedRows()
        }
        .themedList()
        .navigationTitle(Text("settings.fontlicenses.title", tableName: "Settings"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The licence text of one font family.
private struct FontLicenseTextView: View {
    let font: KoreanFont

    var body: some View {
        ScrollView {
            Group {
                if let text = font.licenseText {
                    Text(verbatim: text)
                } else {
                    Text("settings.fontlicenses.missing", tableName: "Settings")
                }
            }
            .font(.footnote)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .themedScreen()
        .navigationTitle(Text(verbatim: font.familyName ?? ""))
        .navigationBarTitleDisplayMode(.inline)
    }
}

#if DEBUG
#Preview {
    NavigationStack { FontLicensesView() }.appEnvironment(AppModel.firstLaunch)
}
#endif
