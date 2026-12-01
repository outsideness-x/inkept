import SwiftData
import SwiftUI

struct StudySetupSheet: View {
    enum CountChoice: String, CaseIterable, Identifiable {
        case ten, twenty, thirty, fifty, allDue, custom
        var id: String { rawValue }

        var value: Int? {
            switch self {
            case .ten: 10
            case .twenty: 20
            case .thirty: 30
            case .fifty: 50
            case .allDue, .custom: nil
            }
        }

        var title: Text {
            switch self {
            case .ten: Text(verbatim: "10")
            case .twenty: Text(verbatim: "20")
            case .thirty: Text(verbatim: "30")
            case .fifty: Text(verbatim: "50")
            case .allDue: Text("study.allDue")
            case .custom: Text("study.custom")
            }
        }
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Query(sort: [SortDescriptor(\SubjectModel.manualSortOrder), SortDescriptor(\SubjectModel.createdAt)])
    private var subjects: [SubjectModel]
    @Query private var cards: [Flashcard]
    @AppStorage("lastSubjectIDs") private var lastSubjectIDs = ""

    let initialSubjectIDs: Set<UUID>
    let initialDeckID: UUID?
    let onStart: (StudySessionRecord) -> Void

    @State private var selectedSubjectIDs: Set<UUID>
    @State private var countChoice = CountChoice.twenty
    @State private var customCount = 20
    @State private var noCards = false

    init(
        initialSubjectIDs: Set<UUID>,
        initialDeckID: UUID?,
        onStart: @escaping (StudySessionRecord) -> Void
    ) {
        self.initialSubjectIDs = initialSubjectIDs
        self.initialDeckID = initialDeckID
        self.onStart = onStart
        _selectedSubjectIDs = State(initialValue: initialSubjectIDs)
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: "study.setup") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    sectionTitle("study.what")
                    scopePicker
                        .padding(.horizontal, 14)
                        .padding(.vertical, 3)
                        .background { PaperPanel(cornerRadius: 14) }
                        .padding(.top, 8)
                    sectionTitle("study.howMany")
                        .padding(.top, 30)
                    countPicker
                        .padding(.top, 12)
                    if countChoice == .custom {
                        customStepper
                            .padding(.top, 14)
                    }
                    TimelineView(.periodic(from: .now, by: 15)) { timeline in
                        sessionSummary(at: timeline.date)
                    }
                    .padding(.top, 26)
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)
                .padding(.bottom, 24)
                .inkeptReadableWidth(600)
            }
        }
        .paperBackground()
        .safeAreaInset(edge: .bottom) {
            Button(action: start) {
                HandwrittenText("study.start", weight: 0.5)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle(kind: .primary, seed: 91))
            .disabled(selectedSubjectIDs.isEmpty && initialDeckID == nil)
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, InkeptPlatform.bottomButtonPadding)
            .inkeptReadableWidth(600)
            .background(alignment: .bottom) { PaperFade() }
        }
        .inkeptSheetFrame(width: 520, height: 640)
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(30)
        .onAppear(perform: restoreSelection)
        .handmadeDialog(
            isPresented: $noCards,
            title: "study.noneAvailable",
            message: Text("study.noneAvailable.message"),
            actions: [HandmadeDialogAction("ok") {}]
        )
    }

    // MARK: - Scope

    @ViewBuilder
    private var scopePicker: some View {
        if let deck = scopedDeck {
            HStack(spacing: 14) {
                InkCheckbox(isOn: true, seed: 505)
                VStack(alignment: .leading, spacing: 2) {
                    HandwrittenText(verbatim: deck.name, weight: 0.3)
                        .font(InkeptTypography.rowTitle)
                        .foregroundStyle(Color.inkeptInk)
                    if let subject = deck.subject {
                        HandwrittenText(verbatim: subject.name)
                            .font(InkeptTypography.note)
                            .foregroundStyle(Color.inkeptGraphite)
                    }
                }
                Spacer()
                Text("count.cards \(deck.allCards.count)")
                    .font(.caption)
                    .foregroundStyle(Color.inkeptGraphite)
            }
            .padding(.vertical, 10)
            .accessibilityElement(children: .combine)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(subjects.enumerated()), id: \.element.id) { index, subject in
                    if index > 0 {
                        Divider().padding(.leading, 40)
                    }
                    subjectToggle(subject)
                }
            }
        }
    }

    private func subjectToggle(_ subject: SubjectModel) -> some View {
        let isOn = selectedSubjectIDs.contains(subject.id)
        return Button {
            if isOn {
                selectedSubjectIDs.remove(subject.id)
            } else {
                selectedSubjectIDs.insert(subject.id)
            }
        } label: {
            HStack(spacing: 14) {
                InkCheckbox(isOn: isOn, seed: subject.id.inkSeed)
                if let icon = SubjectIcon.named(subject.icon) {
                    SubjectIconView(icon: icon, size: 28)
                        .padding(.trailing, -4)
                }
                HandwrittenText(verbatim: subject.name, weight: 0.3)
                    .font(InkeptTypography.display(23, relativeTo: .headline))
                    .foregroundStyle(isOn ? Color.inkeptInk : Color.inkeptGraphite)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Text("count.cards \(subject.cards.count)")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(Color.inkeptGraphite)
            }
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(InkRowStyle())
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: - Count

    private var countPicker: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: dynamicTypeSize.isAccessibilitySize ? 2 : 3)
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(CountChoice.allCases) { choice in
                let chosen = countChoice == choice
                Button {
                    countChoice = choice
                } label: {
                    choice.title
                        .font(InkeptTypography.control)
                        .foregroundStyle(chosen ? Color.inkeptInk : Color.inkeptGraphite)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 5)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background {
                            PaperPanel(cornerRadius: 11, wash: chosen ? Color.inkeptAccent.opacity(0.11) : nil)
                        }
                        .overlay {
                            if chosen {
                                RoundedRectangle(cornerRadius: 11)
                                    .strokeBorder(Color.inkeptAccent.opacity(0.45), lineWidth: 1)
                                    .allowsHitTesting(false)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(InkPressStyle())
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: countChoice)
    }

    private var customStepper: some View {
        HStack(spacing: 18) {
            stepperButton(.minus, label: "decrease") { customCount = max(1, customCount - 5) }
                .disabled(customCount == 1)
            HandwrittenText("count.cards \(customCount)")
                .font(InkeptTypography.sectionTitle)
                .foregroundStyle(Color.inkeptInk)
                .contentTransition(.numericText())
                .frame(maxWidth: .infinity)
            stepperButton(.plus, label: "increase") { customCount = min(500, customCount + 5) }
                .disabled(customCount == 500)
        }
        .sensoryFeedback(.selection, trigger: customCount)
    }

    private func stepperButton(_ kind: InkIconKind, label: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            InkIcon(kind: kind, size: 18)
                .frame(width: 48, height: 48)
                .background { InkBox(seed: 517 + kind.rawValue, cornerRadius: 12, pen: .fine) }
                .contentShape(Rectangle())
        }
        .buttonStyle(InkPressStyle())
        .accessibilityLabel(Text(label))
    }

    // MARK: - Summary

    private func sectionTitle(_ key: LocalizedStringKey) -> some View {
        HandwrittenText(key, weight: 0.3)
            .font(InkeptTypography.sectionTitle)
            .foregroundStyle(Color.inkeptInk)
            .accessibilityAddTraits(.isHeader)
    }

    private var targetCount: Int? {
        countChoice == .custom ? customCount : countChoice.value
    }

    private func sessionSummary(at date: Date) -> some View {
        let selected = StudyQueueBuilder.select(
            from: cards,
            subjectIDs: scopeSubjectIDs,
            deckID: initialDeckID,
            targetCount: targetCount,
            now: date
        ).count
        let availability = StudyQueueBuilder.availability(
            from: cards,
            subjectIDs: scopeSubjectIDs,
            deckID: initialDeckID,
            now: date
        )

        return FlashcardSurface(seed: 441, style: .compact) {
            HStack(alignment: .center, spacing: 16) {
                HandwrittenText(verbatim: "\(selected)", weight: 1)
                    .font(InkeptTypography.display(46, relativeTo: .largeTitle))
                    .foregroundStyle(selected > 0 ? Color.inkeptAccent : Color.inkeptGraphite)
                    .contentTransition(.numericText())
                    .frame(minWidth: 44)
                VStack(alignment: .leading, spacing: 3) {
                    HandwrittenText("study.inSession")
                        .font(InkeptTypography.control)
                        .foregroundStyle(Color.inkeptInk)
                    Text("study.availability \(availability.availableNow) \(availability.scheduledLater)")
                        .font(.subheadline)
                        .foregroundStyle(Color.inkeptGraphite)
                }
                Spacer(minLength: 0)
            }
        }
        .animation(reduceMotion ? nil : .snappy, value: selected)
        .accessibilityElement(children: .combine)
    }

    // MARK: - State

    private var scopedDeck: Deck? {
        guard let initialDeckID else { return nil }
        return subjects.lazy.flatMap(\.allDecks).first { $0.id == initialDeckID }
    }

    private var scopeSubjectIDs: Set<UUID> {
        if let subjectID = scopedDeck?.subject?.id { return [subjectID] }
        return selectedSubjectIDs
    }

    private func restoreSelection() {
        guard selectedSubjectIDs.isEmpty else { return }
        let saved = Set(
            lastSubjectIDs.split(separator: ",").compactMap { UUID(uuidString: String($0)) }
        )
        let available = Set(subjects.map(\.id))
        selectedSubjectIDs = saved.intersection(available)
        if selectedSubjectIDs.isEmpty {
            selectedSubjectIDs = available
        }
    }

    private func start() {
        do {
            let session = try SessionService.start(
                cards: cards,
                subjectIDs: scopeSubjectIDs,
                deckID: initialDeckID,
                targetCount: targetCount,
                context: context
            )
            guard let session else { noCards = true; return }
            if initialDeckID == nil {
                lastSubjectIDs = selectedSubjectIDs.map(\.uuidString).joined(separator: ",")
            }
            onStart(session)
        } catch {
            appState.errorMessage = error.localizedDescription
        }
    }
}
