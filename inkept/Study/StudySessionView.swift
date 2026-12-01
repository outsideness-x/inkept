import SwiftData
import SwiftUI

struct StudySessionView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Query private var cards: [Flashcard]
    @AppStorage("desiredRetention") private var desiredRetention = 0.90
    @AppStorage("didShowRatingHelp") private var didShowRatingHelp = false

    @Bindable var session: StudySessionRecord
    @State private var revealed = false
    @State private var showingBack = false
    @State private var turn: Double = 0
    @State private var isFlipping = false
    @State private var answerInk: Double = 1
    @State private var ratingsVisible = false
    @State private var candidates: [StudyRating: ScheduleCandidate] = [:]
    @State private var reviewTime = Date()
    @State private var showRatingsHelp = false
    @State private var showUndo = false
    @State private var flips = 0
    @State private var grades = 0

    var body: some View {
        VStack(spacing: 0) {
            header
            if session.isActive, let card = currentCard {
                study(card)
            } else {
                StudyCompletionView(session: session)
                    .transition(.opacity)
            }
        }
        .paperBackground()
        .handmadeDialog(
            isPresented: $showRatingsHelp,
            title: "study.ratingsHelp.title",
            message: Text("study.ratingsHelp.message"),
            actions: [HandmadeDialogAction("ok") {}]
        )
        .onAppear(perform: prepareQueue)
        #if DEBUG
        .task {
            // App Store screenshots: `-studyReveal` turns the first card over, ratings and all.
            guard ProcessInfo.processInfo.arguments.contains("-studyReveal") else { return }
            try? await Task.sleep(for: .milliseconds(900))
            if let card = currentCard { revealOrFlip(card) }
        }
        #endif
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.55), trigger: flips)
        .sensoryFeedback(.impact(weight: .light, intensity: 0.8), trigger: grades)
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 4) {
            HStack {
                Button { appState.presentedSession = nil } label: {
                    HandwrittenText("close")
                }
                .buttonStyle(InkButtonStyle(kind: .quiet, seed: 31))
                .keyboardShortcut(.cancelAction)
                Spacer()
                if showUndo {
                    Button(action: undo) {
                        HStack(spacing: 5) {
                            InkIcon(kind: .undo, color: .inkeptAccent, size: 17)
                            HandwrittenText("undo")
                        }
                    }
                    .buttonStyle(InkButtonStyle(kind: .quiet, seed: 32))
                    .keyboardShortcut("z", modifiers: .command)
                    .transition(.opacity)
                }
            }
            if session.isActive, currentCard != nil {
                VStack(alignment: .leading, spacing: 6) {
                    Text("study.progress \(position) \(total)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.inkeptGraphite)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    StudyProgressLine(fraction: progress)
                        .frame(height: 4)
                }
                .padding(.horizontal, 10)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .inkeptReadableWidth(620)
    }

    // MARK: - Card

    private func study(_ card: Flashcard) -> some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
                let cardHeight = min(max(proxy.size.height * 0.69, 248), 540)
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        HandwrittenText(verbatim: card.deckContext)
                            .font(InkeptTypography.note)
                            .foregroundStyle(Color.inkeptGraphite)
                            .lineLimit(2)
                            .padding(.leading, 4)
                        studyCard(card, height: cardHeight)
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                    .inkeptReadableWidth(620)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
            }
            .id(card.id)
            .transition(cardTransition)

            answerControls(for: card)
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 8)
                .inkeptReadableWidth(620)
        }
    }

    private func studyCard(_ card: Flashcard, height: CGFloat) -> some View {
        let accent = showingBack ? InkPencil.blue.color : Color.inkeptAccent
        let padding = FlashcardSurfaceStyle.study.padding
        return FlashcardSurface(seed: card.id.inkSeed, style: .study, accent: accent) {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    FlashcardSideLabel(title: showingBack ? "card.back" : "card.front", accent: accent)
                    InkLine(seed: card.id.inkSeed ^ 0x11, pen: .hairline)
                        .ink(accent.opacity(0.65))
                        .frame(height: 4)
                        .accessibilityHidden(true)
                }
                Spacer(minLength: 0)
                CardContentView(
                    markdown: showingBack ? card.backMarkdown : card.frontMarkdown,
                    context: .study
                )
                .opacity(showingBack ? answerInk : 1)
                .offset(y: showingBack && !reduceMotion ? (1 - answerInk) * 4 : 0)
                Spacer(minLength: 0)
                HStack(spacing: 7) {
                    Spacer(minLength: 0)
                    InkIcon(kind: .flip, color: .inkeptGraphite, size: 17)
                    HandwrittenText(revealed ? "study.tapFlip" : "study.tapReveal")
                        .font(InkeptTypography.caption)
                        .foregroundStyle(Color.inkeptGraphite)
                }
                .accessibilityHidden(true)
            }
            .frame(minHeight: max(height - padding.top - padding.bottom, 100))
        }
        .rotation3DEffect(.degrees(turn), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
        .contentShape(Rectangle())
        .onTapGesture { revealOrFlip(card) }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text(revealed ? "study.tapFlip" : "study.tapReveal"))
        .accessibilityAction(named: Text(showingBack ? "card.front" : "card.back")) {
            revealOrFlip(card)
        }
    }

    private var cardTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .offset(x: 60, y: 8).combined(with: .opacity),
            removal: .offset(x: -80, y: 4).combined(with: .opacity)
        )
    }

    // MARK: - Answer

    private func answerControls(for card: Flashcard) -> some View {
        ZStack(alignment: .bottom) {
            Button { revealOrFlip(card) } label: {
                HStack(spacing: 10) {
                    InkIcon(kind: .flip, color: .inkeptInk, size: 19)
                    HandwrittenText("study.showAnswer")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(InkButtonStyle(kind: .secondary, seed: 57))
            .keyboardShortcut(.space, modifiers: [])
            .opacity(revealed ? 0 : 1)
            .allowsHitTesting(!revealed)
            .accessibilityHidden(revealed)

            ratings(for: card)
                .opacity(ratingsVisible ? 1 : 0)
                .offset(y: ratingsVisible || reduceMotion ? 0 : 10)
                .allowsHitTesting(ratingsVisible)
                .accessibilityHidden(!ratingsVisible)
        }
    }

    private func ratings(for card: Flashcard) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                HandwrittenText("study.rate")
                    .font(InkeptTypography.note)
                    .foregroundStyle(Color.inkeptGraphite)
                Spacer()
                InkIconButton(kind: .info, label: "study.ratingsHelp.title", color: .inkeptGraphite, size: 19) {
                    showRatingsHelp = true
                }
                .padding(.trailing, -8)
            }
            .padding(.leading, 6)
            let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: dynamicTypeSize.isAccessibilitySize ? 2 : 4)
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(StudyRating.allCases) { rating in
                    // Measure the ratings before reveal so that the card holds its position during the flip.
                    let candidate = candidates[rating]
                    let interval = candidate.map { InkeptFormatters.interval(from: reviewTime, to: $0.schedule.due) }
                    RatingButton(rating: rating, interval: interval ?? " ") {
                        if let candidate { grade(rating, candidate: candidate, card: card) }
                    }
                    .disabled(candidate == nil)
                }
            }
        }
    }

    // MARK: - Actions

    private func revealOrFlip(_ card: Flashcard) {
        guard !isFlipping else { return }

        if revealed {
            flipCard(toBack: !showingBack)
            return
        }

        reviewTime = .now
        do {
            candidates = try ReviewService().candidates(
                for: card,
                at: reviewTime,
                desiredRetention: desiredRetention
            )
            let needsHelp = !didShowRatingHelp
            didShowRatingHelp = true
            revealed = true
            ratingsVisible = false
            flipCard(toBack: true) {
                withAnimation(.easeOut(duration: 0.22)) {
                    ratingsVisible = true
                }
                if needsHelp {
                    showRatingsHelp = true
                }
            }
        } catch {
            appState.errorMessage = error.localizedDescription
        }
    }

    private func flipCard(toBack: Bool, completion: (() -> Void)? = nil) {
        guard showingBack != toBack else {
            completion?()
            return
        }
        flips += 1

        if reduceMotion {
            withAnimation(.easeOut(duration: 0.15)) {
                showingBack = toBack
                answerInk = 1
            }
            completion?()
            return
        }

        isFlipping = true
        withAnimation(.easeIn(duration: 0.14)) {
            turn = 88
        }

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(140))
            var quiet = Transaction()
            quiet.disablesAnimations = true
            withTransaction(quiet) {
                showingBack = toBack
                turn = -88
                answerInk = toBack ? 0 : 1
            }
            withAnimation(.spring(duration: 0.42, bounce: 0.3)) {
                turn = 0
            }
            if toBack {
                withAnimation(.easeOut(duration: 0.5).delay(0.08)) {
                    answerInk = 1
                }
            }
            try? await Task.sleep(for: .milliseconds(220))
            isFlipping = false
            completion?()
        }
    }

    private var currentCard: Flashcard? {
        guard let id = session.queueCardIDs.first else { return nil }
        return cards.first { $0.id == id }
    }

    private var total: Int {
        max(session.admittedCardIDs.count, 1)
    }

    private var finished: Int {
        max(0, session.admittedCardIDs.count - session.queueCardIDs.count)
    }

    private var position: Int {
        min(finished + 1, total)
    }

    private var progress: Double {
        Double(finished) / Double(total)
    }

    private func grade(_ rating: StudyRating, candidate: ScheduleCandidate, card: Flashcard) {
        grades += 1
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.42, bounce: 0.18)) {
            do {
                try ReviewService().apply(
                    rating,
                    candidate: candidate,
                    to: card,
                    in: session,
                    context: context,
                    at: reviewTime
                )
                resetFace()
                SessionService.refreshQueue(session, cards: cards)
                try context.save()
                showUndo = true
            } catch {
                appState.errorMessage = error.localizedDescription
            }
        }
    }

    private func undo() {
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.42, bounce: 0.18)) {
            do {
                try ReviewService().undoLastReview(in: session, context: context)
                resetFace()
                showUndo = false
            } catch {
                appState.errorMessage = error.localizedDescription
            }
        }
    }

    private func resetFace() {
        revealed = false
        showingBack = false
        ratingsVisible = false
        turn = 0
        answerInk = 1
        candidates = [:]
    }

    private func prepareQueue() {
        let existingIDs = Set(cards.map(\.id))
        session.queueCardIDs.removeAll { !existingIDs.contains($0) }
        SessionService.refreshQueue(session, cards: cards)
        try? context.save()
    }
}

/// How far through the session you are.
struct StudyProgressLine: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let fraction: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.inkeptInk.opacity(0.12))
                Capsule()
                    .fill(Color.inkeptAccent)
                    .frame(width: proxy.size.width * min(max(fraction, 0), 1))
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.35), value: fraction)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
