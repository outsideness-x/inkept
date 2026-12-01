import SwiftData
import SwiftUI

/// What the detail column of the split layout shows.
enum LibraryDestination: Hashable {
    case subject(UUID)
    case search
}

/// Every subject on one page. On iPhone it is the first screen; on iPad and the Mac it is the sidebar,
/// and choosing a subject opens it beside the list instead of on top of it.
struct LibraryView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Environment(Vault.self) private var vault
    @Query(sort: [SortDescriptor(\SubjectModel.manualSortOrder), SortDescriptor(\SubjectModel.createdAt)])
    private var subjects: [SubjectModel]
    @Query private var cards: [Flashcard]
    @Query private var sessions: [StudySessionRecord]

    /// Present when the library is the sidebar of a split layout.
    var selection: Binding<LibraryDestination?>?

    @State private var showCreate = false
    @State private var showVaultSetup = false
    @State private var manageSubject: SubjectModel?
    @State private var renameSubject: SubjectModel?
    @State private var iconSubject: SubjectModel?
    @State private var deleteSubject: SubjectModel?

    private var isSidebar: Bool { selection != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                if subjects.isEmpty {
                    QuietEmptyState(
                        title: "library.empty",
                        actionTitle: "subject.make",
                        action: { showCreate = true }
                    )
                    .padding(.top, 24)
                    // On a new device the library may be waiting in a folder already.
                    if vault.location == nil {
                        Button { showVaultSetup = true } label: {
                            HandwrittenText("library.openFolder")
                                .multilineTextAlignment(.center)
                        }
                        .buttonStyle(InkButtonStyle(kind: .quiet, seed: 146))
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                    }
                } else {
                    TimelineView(.everyMinute) { timeline in
                        today(at: timeline.date)
                    }
                    .padding(.top, isSidebar ? 4 : 20)
                    subjectList
                        .padding(.top, isSidebar ? 20 : 24)
                    newSubjectButton
                        .padding(.top, 10)
                }
            }
            .padding(.horizontal, isSidebar ? 16 : 22)
            .padding(.top, topInset)
            .padding(.bottom, 40)
            .inkeptReadableWidth()
        }
        .scrollIndicators(isSidebar ? .never : .automatic)
        .paperBackground()
        .inkeptHidesSystemBar()
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 0) {
                if !cards.isEmpty {
                    bottomActions
                }
                if !isSidebar {
                    @Bindable var appState = appState
                    InkeptTabBar(selection: $appState.section)
                }
            }
            .background(alignment: .bottom) { PaperFade() }
        }
        .sheet(isPresented: $showVaultSetup) {
            VaultSetupView(isSheet: true)
        }
        .sheet(isPresented: $showCreate) {
            NameEditorSheet(title: "subject.new", initialIcon: nil) { name, icon in
                let order = (subjects.map(\.manualSortOrder).max() ?? -1) + 1
                let subject = SubjectModel(name: name, manualSortOrder: order, icon: icon)
                context.insert(subject)
                save()
                selection?.wrappedValue = .subject(subject.id)
            }
        }
        .sheet(item: $renameSubject) { subject in
            NameEditorSheet(title: "subject.rename", initialValue: subject.name, initialIcon: subject.icon) { name, icon in
                subject.name = name
                subject.icon = icon
                subject.updatedAt = .now
                save()
            }
        }
        .sheet(item: $iconSubject) { subject in
            SubjectIconPicker(name: subject.name, selection: subject.icon) { icon in
                subject.icon = icon
                subject.updatedAt = .now
                save()
            }
        }
        .handmadeDialog(
            isPresented: Binding(
                get: { manageSubject != nil },
                set: { if !$0 { manageSubject = nil } }
            ),
            title: "subject",
            message: Text(verbatim: manageSubject?.name ?? ""),
            actions: subjectActions
        )
        .handmadeDialog(
            isPresented: Binding(
                get: { deleteSubject != nil },
                set: { if !$0 { deleteSubject = nil } }
            ),
            title: "subject.delete.title",
            message: Text("subject.delete.message"),
            actions: [
                HandmadeDialogAction("delete", role: .destructive) {
                    if let deleteSubject {
                        if selection?.wrappedValue == .subject(deleteSubject.id) {
                            selection?.wrappedValue = nil
                        }
                        context.delete(deleteSubject)
                        save()
                    }
                    deleteSubject = nil
                },
                HandmadeDialogAction("cancel", role: .cancel) { deleteSubject = nil }
            ]
        )
        .onChange(of: appState.requestedCommand) { _, command in
            guard command == .newSubject else { return }
            appState.requestedCommand = nil
            showCreate = true
        }
    }

    /// Room for the window buttons, which sit on the paper at the top of the sidebar on the Mac.
    private var topInset: CGFloat {
        isSidebar && InkeptPlatform.isMac ? 30 : 6
    }

    @ViewBuilder
    private var header: some View {
        if let selection {
            @Bindable var appState = appState
            SidebarHeader(
                section: $appState.section,
                searchSelected: selection.wrappedValue == .search,
                onSearch: { selection.wrappedValue = .search }
            )
        } else {
            phoneHeader
        }
    }

    private var phoneHeader: some View {
        HStack(alignment: .center, spacing: 1) {
            InkeptWordmark()
            Spacer(minLength: 6)
            NavigationLink { SearchView() } label: {
                InkToolbarIcon(kind: .search)
            }
            .buttonStyle(InkPressStyle())
            .accessibilityLabel(Text("search"))
            NavigationLink { SettingsView() } label: {
                InkToolbarIcon(kind: .settings)
            }
            .buttonStyle(InkPressStyle())
            .accessibilityLabel(Text("settings"))
        }
    }

    @ViewBuilder
    private func today(at date: Date) -> some View {
        let due = cards.dueTodayCount(now: date)
        let fresh = cards.count { $0.state == .new }
        let status: Text = if due > 0 {
            Text("home.dueToday \(due)")
        } else if fresh > 0 {
            Text("home.newReady \(fresh)")
        } else if let next = cards.lazy.map(\.due).filter({ $0 > date }).min() {
            Text("home.caughtUp \(next.formatted(.relative(presentation: .named)))")
        } else {
            Text("home.noCards")
        }
        if isSidebar {
            status
                .font(InkeptTypography.note)
                .foregroundStyle(Color.inkeptGraphite)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            let accent = due > 0 || fresh > 0 ? Color.inkeptAccent : InkPencil.blue.color
            HStack(spacing: 14) {
                HandwrittenText(text: status, weight: 0.4)
                    .font(InkeptTypography.display(27, relativeTo: .title3))
                    .foregroundStyle(Color.inkeptInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                StackedCardsDoodle(accent: accent, width: 54)
                    .frame(width: 64, height: 64)
                    .background(accent.opacity(0.12), in: Circle())
            }
            .padding(.horizontal, 17)
            .padding(.vertical, 13)
            .background { PaperPanel(wash: accent.opacity(0.045)) }
        }
    }

    @ViewBuilder
    private var subjectList: some View {
        if let selection {
            LazyVStack(spacing: 6) {
                ForEach(subjects, id: \.id) { subject in
                    let isSelected = selection.wrappedValue == .subject(subject.id) && !appState.showsSettings
                    Button {
                        selection.wrappedValue = .subject(subject.id)
                        appState.showsSettings = false
                    } label: {
                        LibraryRow(
                            title: subject.name,
                            dueCount: subject.cards.dueTodayCount(),
                            totalCount: subject.cards.count,
                            compact: true,
                            icon: .subject(subject.icon)
                        )
                        .padding(.leading, 14)
                        .padding(.trailing, 40)
                    }
                    .buttonStyle(SidebarRowStyle(isSelected: isSelected))
                    .overlay(alignment: .trailing) {
                        InkIconButton(kind: .more, label: "actions", color: .inkeptGraphite, size: 18) {
                            manageSubject = subject
                        }
                        .padding(.trailing, 2)
                    }
                    .inkeptContextMenu(subjectActions(for: subject))
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        } else {
            LazyVStack(spacing: 9) {
                ForEach(subjects, id: \.id) { subject in
                    HStack(spacing: 0) {
                        NavigationLink {
                            SubjectDetailView(subject: subject)
                        } label: {
                            LibraryRow(
                                title: subject.name,
                                dueCount: subject.cards.dueTodayCount(),
                                totalCount: subject.cards.count,
                                icon: .subject(subject.icon)
                            )
                        }
                        .buttonStyle(InkRowStyle())

                        InkIconButton(kind: .more, label: "actions", color: .inkeptGraphite, size: 20) {
                            manageSubject = subject
                        }
                        .padding(.trailing, 2)
                    }
                    .padding(.leading, 14)
                    .background { PaperPanel(cornerRadius: 14) }
                }
            }
        }
    }

    private var newSubjectButton: some View {
        Button { showCreate = true } label: {
            HStack(spacing: 8) {
                InkIcon(kind: .plus, color: .inkeptAccent, size: 18)
                HandwrittenText("subject.new")
            }
        }
        .buttonStyle(InkButtonStyle(kind: .quiet, seed: 44))
        .padding(.leading, -10)
    }

    private var bottomActions: some View {
        VStack(spacing: 10) {
            if let activeSession {
                Button {
                    appState.presentedSession = activeSession
                } label: {
                    HandwrittenText("study.continue")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle(kind: .secondary, seed: 72))
            }
            Button {
                appState.prepareStudy()
            } label: {
                HStack(spacing: 14) {
                    StackedCardsDoodle(
                        ink: .inkeptOnAccent,
                        accent: .inkeptOnAccent,
                        paper: .inkeptAccent,
                        width: 36
                    )
                    HandwrittenText("study", weight: 0.6)
                    Spacer()
                    InkIcon(kind: .forward, color: .inkeptOnAccent, size: 22)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle(kind: .primary, seed: 8))
        }
        .padding(.horizontal, isSidebar ? 14 : 20)
        .padding(.top, 14)
        .padding(.bottom, isSidebar ? max(14, InkeptPlatform.bottomButtonPadding) : 4)
        .inkeptReadableWidth(600)
    }

    private var activeSession: StudySessionRecord? {
        sessions.lazy.filter(\.isActive).max { $0.updatedAt < $1.updatedAt }
    }

    private var subjectActions: [HandmadeDialogAction] {
        guard let subject = manageSubject else { return [] }
        return subjectActions(for: subject) + [
            HandmadeDialogAction("cancel", role: .cancel) { manageSubject = nil }
        ]
    }

    private func subjectActions(for subject: SubjectModel) -> [HandmadeDialogAction] {
        var actions = [
            HandmadeDialogAction("rename", role: .plain) {
                manageSubject = nil
                renameSubject = subject
            },
            HandmadeDialogAction("icon.choose", role: .plain) {
                manageSubject = nil
                iconSubject = subject
            },
        ]
        if let index = subjects.firstIndex(where: { $0.id == subject.id }) {
            if index > subjects.startIndex {
                actions.append(
                    HandmadeDialogAction("move.up", role: .plain) {
                        move(subject, by: -1)
                    }
                )
            }
            if index < subjects.index(before: subjects.endIndex) {
                actions.append(
                    HandmadeDialogAction("move.down", role: .plain) {
                        move(subject, by: 1)
                    }
                )
            }
        }
        actions.append(
            HandmadeDialogAction("delete", role: .destructive) {
                manageSubject = nil
                deleteSubject = subject
            }
        )
        return actions
    }

    private func move(_ subject: SubjectModel, by offset: Int) {
        guard let index = subjects.firstIndex(where: { $0.id == subject.id }) else { return }
        let destination = index + offset
        guard subjects.indices.contains(destination) else { return }
        let other = subjects[destination]
        let oldOrder = subject.manualSortOrder
        subject.manualSortOrder = other.manualSortOrder
        other.manualSortOrder = oldOrder
        save()
    }

    private func save() {
        do { try context.save() } catch { appState.errorMessage = error.localizedDescription }
    }
}

/// Paper that fades in behind controls pinned to the bottom of a scrolling page.
struct PaperFade: View {
    var body: some View {
        PaperBackground()
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black, location: 0.28),
                        .init(color: .black, location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            }
    }
}
