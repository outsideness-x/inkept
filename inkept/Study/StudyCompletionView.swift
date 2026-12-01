import SwiftData
import SwiftUI

struct StudyCompletionView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let session: StudySessionRecord

    @State private var tick: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
                ScrollView {
                    FlashcardSurface(seed: 90, accent: InkPencil.teal.color) {
                        VStack(spacing: 18) {
                            StackedCardsDoodle(accent: InkPencil.teal.color, width: 90)
                                .padding(12)
                                .background(InkPencil.teal.color.opacity(0.1), in: Circle())
                                .overlay(alignment: .bottomTrailing) {
                                    InkTick(seed: 91, pen: .marker, progress: tick)
                                        .fill(Color.inkeptAccent)
                                        .frame(width: 46, height: 42)
                                        .rotationEffect(.degrees(-8))
                                        .allowsHitTesting(false)
                                        .accessibilityHidden(true)
                                }
                            HandwrittenText("done.", weight: 1)
                                .font(InkeptTypography.display(49, relativeTo: .largeTitle))
                                .foregroundStyle(Color.inkeptInk)
                                .accessibilityAddTraits(.isHeader)
                            Text(verbatim: summary)
                                .font(.subheadline)
                                .foregroundStyle(Color.inkeptGraphite)
                        }
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                    }
                    .frame(maxWidth: 410)
                    .padding(.vertical, 20)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            VStack(spacing: 6) {
                Button(action: finish) {
                    HandwrittenText("study.backLibrary", weight: 0.5)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(InkButtonStyle(kind: .primary, seed: 63))
                Button(action: studyMore) {
                    HandwrittenText("study.more")
                }
                .buttonStyle(InkButtonStyle(kind: .quiet, seed: 64))
            }
            .inkeptReadableWidth(560)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
        .sensoryFeedback(.success, trigger: tick == 1)
        .onAppear {
            if reduceMotion {
                tick = 1
            } else {
                withAnimation(.easeOut(duration: 0.38).delay(0.18)) { tick = 1 }
            }
        }
    }

    private func finish() {
        session.isActive = false
        try? context.save()
        appState.presentedSession = nil
    }

    private func studyMore() {
        finish()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            appState.prepareStudy(subjectIDs: Set(session.subjectIDs), deckID: session.deckID)
        }
    }

    private var summary: String {
        let cards = session.admittedCardIDs.count
        let fresh = session.initialNewCount
        let reviews = max(0, cards - fresh)
        var parts = [String(localized: "count.cards \(cards)")]
        if fresh > 0 { parts.append(String(localized: "count.new \(fresh)")) }
        if reviews > 0 { parts.append(String(localized: "count.reviews \(reviews)")) }
        return parts.joined(separator: "  ·  ")
    }
}
