import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(Vault.self) private var vault
    @Environment(LibraryFolder.self) private var library: LibraryFolder?
    @Environment(AppState.self) private var appState: AppState?
    @Environment(\.inkeptIsNavigationRoot) private var isColumnRoot
    @AppStorage("desiredRetention") private var desiredRetention = 0.90
    @AppStorage("appearanceMode") private var appearanceMode = AppearanceMode.system.rawValue

    @State private var exportDocument = BackupDocument()
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var showSRSExplanation = false
    @State private var resultMessage: String?
    @State private var showVaultSetup = false
    @State private var language = AppLanguage.chosen

    var body: some View {
        VStack(spacing: 0) {
            InkeptNavigationHeader(backTitle: String(localized: "library")) {
                if isColumnRoot {
                    Button {
                        withAnimation(.easeOut(duration: 0.18)) { appState?.showsSettings = false }
                    } label: {
                        HandwrittenText("done", weight: 0.4)
                    }
                    .buttonStyle(InkButtonStyle(kind: .quiet, seed: 145))
                    .keyboardShortcut(.cancelAction)
                }
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 26) {
                    heading
                    section("settings.study", icon: .card, color: .inkeptAccent) {
                        studySettings
                    }
                    section("settings.appearance", icon: .picture, color: InkPencil.blue.color) {
                        appearancePicker
                    }
                    section("settings.language", icon: .typeface, color: InkPencil.purple.color) {
                        languagePicker
                    }
                    section("settings.notes", icon: .folder, color: InkPencil.brown.color) {
                        notesSettings
                    }
                    section("settings.data", icon: .download, color: InkPencil.teal.color) {
                        dataSettings
                    }
                    section("settings.about", icon: .info, color: InkPencil.blue.color) {
                        VStack(alignment: .leading, spacing: 10) {
                            AboutCard()
                            AboutLinks()
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 44)
                .inkeptReadableWidth()
            }
        }
        .environment(\.inkWobble, 0)
        .paperBackground()
        .inkeptHidesSystemBar()
        .fileExporter(
            isPresented: $showExporter,
            document: exportDocument,
            contentType: .json,
            defaultFilename: backupFilename
        ) { result in
            switch result {
            case .success: resultMessage = String(localized: "backup.exported")
            case .failure(let error): resultMessage = error.localizedDescription
            }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
            importBackup(result)
        }
        .handmadeDialog(
            isPresented: Binding(
                get: { resultMessage != nil },
                set: { if !$0 { resultMessage = nil } }
            ),
            title: "backup.result",
            message: Text(verbatim: resultMessage ?? ""),
            actions: [
                HandmadeDialogAction("ok") { resultMessage = nil }
            ]
        )
        .sheet(isPresented: $showSRSExplanation) {
            SRSExplainerSheet()
        }
        .sheet(isPresented: $showVaultSetup) {
            VaultSetupView(isSheet: true)
        }
    }

    private var heading: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                HandwrittenText("settings", weight: 0.7)
                    .font(InkeptTypography.wordmark)
                    .foregroundStyle(Color.inkeptInk)
                    .accessibilityAddTraits(.isHeader)
                TitleSwash(seed: 145, width: 66)
            }
            Spacer(minLength: 0)
            InkIcon(kind: .settings, color: .inkeptAccent, size: 31)
                .frame(width: 53, height: 53)
                .background { PaperPanel(cornerRadius: 16, wash: Color.inkeptAccent.opacity(0.07)) }
        }
    }

    private func section<Content: View>(
        _ title: LocalizedStringKey,
        icon: InkIconKind,
        color: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                InkIcon(kind: icon, color: color, size: 19)
                    .frame(width: 32, height: 32)
                    .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
                HandwrittenText(title, weight: 0.4)
                    .font(InkeptTypography.sectionTitle)
                    .foregroundStyle(Color.inkeptInk)
                    .accessibilityAddTraits(.isHeader)
            }
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var studySettings: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("settings.retention")
                    .font(InkeptTypography.control)
                    .foregroundStyle(Color.inkeptInk)
                Spacer(minLength: 0)
                Text(desiredRetention, format: .percent.precision(.fractionLength(0)))
                    .font(.system(.title2, design: .rounded).weight(.medium))
                    .foregroundStyle(Color.inkeptAccent)
                    .monospacedDigit()
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.inkeptAccent.opacity(0.09), in: Capsule())
                    .contentTransition(.numericText())
                    .animation(.snappy, value: desiredRetention)
                    .accessibilityHidden(true)
            }
            InkSlider(
                value: $desiredRetention,
                range: 0.70...0.97,
                step: 0.01,
                accessibilityLabel: Text("settings.retention"),
                marks: [0.90]
            )
            Text("settings.retention.help")
                .font(.subheadline)
                .foregroundStyle(Color.inkeptGraphite)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
            Button { showSRSExplanation = true } label: {
                HStack(spacing: 8) {
                    Text("settings.srs.open")
                        .fixedSize(horizontal: false, vertical: true)
                    InkIcon(kind: .forward, color: .inkeptAccent, size: 17)
                }
            }
            .buttonStyle(InkButtonStyle(kind: .quiet, seed: 144))
            .padding(.leading, -10)
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 4)
        .background { PaperPanel(wash: Color.inkeptAccent.opacity(0.027)) }
    }

    private var appearancePicker: some View {
        InkChoiceRow(
            selection: $appearanceMode,
            options: [
                .init(value: AppearanceMode.system.rawValue, title: Text("appearance.system"), symbol: "circle.lefthalf.filled"),
                .init(value: AppearanceMode.light.rawValue, title: Text("appearance.light"), symbol: "sun.max"),
                .init(value: AppearanceMode.dark.rawValue, title: Text("appearance.dark"), symbol: "moon.stars"),
            ],
            seed: 380
        )
    }

    /// English or Russian. It changes when inkept opens again, and until then a note says so in the
    /// language just chosen, so it can be read by whoever chose it.
    private var languagePicker: some View {
        VStack(alignment: .leading, spacing: 4) {
            InkChoiceRow(
                selection: $language,
                options: AppLanguage.allCases.map { .init(value: $0, title: Text(verbatim: $0.name)) },
                seed: 390
            )
            if language != .current {
                languageNote
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: language)
        .onChange(of: language) { _, language in AppLanguage.chosen = language }
    }

    private var languageNote: some View {
        VStack(alignment: .leading, spacing: 2) {
            #if os(macOS)
            HandwrittenText(verbatim: language.localized("settings.language.relaunch.note"))
                .font(InkeptTypography.note)
                .foregroundStyle(Color.inkeptGraphite)
                .fixedSize(horizontal: false, vertical: true)
            Button { AppLanguage.relaunch() } label: {
                HandwrittenText(verbatim: language.localized("settings.language.relaunch"))
            }
            .buttonStyle(InkButtonStyle(kind: .quiet, seed: 391))
            .padding(.leading, -10)
            #else
            HandwrittenText(verbatim: language.localized("settings.language.reopen"))
                .font(InkeptTypography.note)
                .foregroundStyle(Color.inkeptGraphite)
                .fixedSize(horizontal: false, vertical: true)
            #endif
        }
    }

    private var dataSettings: some View {
        VStack(spacing: 0) {
            dataRow("backup.export", note: "backup.export.note", icon: .upload, action: exportBackup)
            Divider().padding(.leading, 50)
            dataRow("backup.import", note: "backup.import.note", icon: .download) {
                showImporter = true
            }
        }
        .padding(.horizontal, 14)
        .background { PaperPanel() }
    }

    private var notesSettings: some View {
        VStack(alignment: .leading, spacing: 5) {
            folderRow
            Divider().padding(.leading, 50)
            Text(vault.location == nil ? "settings.folder.none.note" : "settings.folder.note")
                .font(.subheadline)
                .foregroundStyle(Color.inkeptGraphite)
                .fixedSize(horizontal: false, vertical: true)
            if case .failed(let message) = library?.status {
                Text(verbatim: message)
                    .font(.subheadline)
                    .foregroundStyle(Color.inkeptAccent)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 14)
        .background { PaperPanel() }
    }

    private var folderRow: some View {
        Button { showVaultSetup = true } label: {
            SettingsActionLabel(
                title: Text(verbatim: vaultTitle),
                detail: Text("settings.notes.change"),
                icon: vault.location?.kind == .iCloud ? .cloud : .folder,
                color: InkPencil.brown.color
            )
        }
        .buttonStyle(InkRowStyle())
    }

    private var vaultTitle: String {
        switch vault.location?.kind {
        case .iCloud: String(localized: "notes.setup.icloud")
        case .device: String(localized: "notes.setup.device")
        case .folder: vault.rootURL?.lastPathComponent ?? String(localized: "notes.setup.folder")
        case nil: String(localized: "settings.notes.none")
        }
    }

    private func dataRow(
        _ title: LocalizedStringKey,
        note: LocalizedStringKey,
        icon: InkIconKind,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            SettingsActionLabel(title: Text(title), detail: Text(note), icon: icon, color: InkPencil.teal.color)
        }
        .buttonStyle(InkRowStyle())
    }

    private var backupFilename: String {
        let date = Date.now.formatted(.iso8601.year().month().day())
        return "inkept-backup-\(date)"
    }

    private func exportBackup() {
        do {
            let data = try BackupService.export(
                context: context,
                settings: BackupSettings(
                    desiredRetention: desiredRetention,
                    appearanceMode: appearanceMode
                )
            )
            exportDocument = BackupDocument(data: data)
            showExporter = true
        } catch {
            resultMessage = error.localizedDescription
        }
    }

    private func importBackup(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            let archive = try BackupService.decode(Data(contentsOf: url))
            let settings = try BackupService.importArchive(archive, context: context)
            desiredRetention = settings.desiredRetention
            appearanceMode = settings.appearanceMode
            resultMessage = String(localized: "backup.imported")
        } catch {
            resultMessage = error.localizedDescription
        }
    }
}

private struct SettingsActionLabel: View {
    let title: Text
    let detail: Text
    let icon: InkIconKind
    let color: Color
    var trailingIcon: InkIconKind = .forward

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            InkIcon(kind: icon, color: color, size: 21)
                .frame(width: 38, height: 38)
                .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 3) {
                title
                    .font(InkeptTypography.control)
                    .foregroundStyle(Color.inkeptInk)
                detail
                    .font(.subheadline)
                    .foregroundStyle(Color.inkeptGraphite)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            InkIcon(kind: trailingIcon, color: .inkeptGraphite, size: 16)
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// The colophon: what inkept is, and whose cards these are.
private struct AboutCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            InkeptWordmark()
            Text("about.tagline")
                .font(InkeptTypography.body)
                .foregroundStyle(Color.inkeptInk)
                .fixedSize(horizontal: false, vertical: true)
            Divider()
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("about.openSource")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.inkeptInk)
                    Text(verbatim: versionText)
                        .font(.caption)
                        .foregroundStyle(Color.inkeptGraphite)
                        .monospacedDigit()
                }
                Spacer(minLength: 0)
                HandwrittenText(verbatim: "MIT", weight: 0.6)
                    .font(InkeptTypography.body)
                    .foregroundStyle(Color.inkeptAccent)
                    .inkCircled(seed: 738, inset: CGSize(width: -12, height: -6))
                    .rotationEffect(.degrees(-5))
                    .padding(.trailing, 10)
                    .accessibilityLabel(Text("about.mit"))
            }
            Text("about.ownership")
                .font(.subheadline)
                .foregroundStyle(Color.inkeptGraphite)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(17)
        .background { PaperPanel(wash: InkPencil.sky.color.opacity(0.10)) }
    }

    private var versionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return String(localized: "about.version \(version) \(build)")
    }
}

/// Where inkept lives outside the app: the privacy policy, the licence, the source, the work it's
/// built on, and where to ask for help. Each opens in the browser.
private struct AboutLinks: View {
    var body: some View {
        VStack(spacing: 0) {
            row("about.privacy", note: "about.privacy.note", icon: .check, url: InkeptLinks.privacy)
            divider
            row("about.license", note: "about.license.note", icon: .card, url: InkeptLinks.license)
            divider
            row("about.source", note: "about.source.note", icon: .folder, url: InkeptLinks.repository)
            divider
            row("about.acknowledgements", note: "about.acknowledgements.note", icon: .links, url: InkeptLinks.acknowledgements)
            divider
            row("about.support", note: "about.support.note", icon: .info, url: InkeptLinks.support)
        }
        .padding(.horizontal, 14)
        .background { PaperPanel() }
    }

    private var divider: some View {
        Divider().padding(.leading, 50)
    }

    private func row(_ title: LocalizedStringKey, note: LocalizedStringKey, icon: InkIconKind, url: URL) -> some View {
        Link(destination: url) {
            SettingsActionLabel(title: Text(title), detail: Text(note), icon: icon, color: InkPencil.blue.color, trailingIcon: .external)
        }
        .buttonStyle(InkRowStyle())
        .accessibilityHint(Text("about.opensInBrowser"))
    }
}
