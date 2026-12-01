import SwiftUI

/// A spiral notebook, drawn in the same pen as the stacked cards: the mark for notes.
struct NotebookDoodle: View {
    var ink: Color = .inkeptInk
    var accent: Color = .inkeptAccent
    var paper: Color = .inkeptCardPaper
    var width: CGFloat = 58

    var body: some View {
        let height = width * 1.12
        let scale = max(width / 58, 0.45)
        let pen = InkPen.pen.scaled(by: scale)
        let hairline = InkPen.hairline.scaled(by: max(scale, 0.7))
        ZStack(alignment: .topLeading) {
            InkPatch(seed: 6_101, cornerRadius: width * 0.08)
                .fill(paper)
            // Ruling, and the red margin a notebook page has.
            ForEach(0..<4, id: \.self) { line in
                InkLine(seed: 6_110 + line, pen: hairline)
                    .fill(ink.opacity(0.45))
                    .frame(width: width * 0.56, height: 4)
                    .offset(x: width * 0.3, y: height * (0.26 + CGFloat(line) * 0.17))
            }
            InkLine(seed: 6_120, pen: hairline, vertical: true)
                .fill(accent)
                .frame(width: 4, height: height * 0.86)
                .offset(x: width * 0.22, y: height * 0.07)
            InkRoundedRect(seed: 6_101, cornerRadius: width * 0.08, pen: pen)
                .ink(ink)
            // Rings through the spine.
            ForEach(0..<4, id: \.self) { ring in
                InkEllipse(seed: 6_130 + ring, pen: pen)
                    .fill(ink)
                    .frame(width: width * 0.2, height: width * 0.11)
                    .offset(x: -width * 0.08, y: height * (0.14 + CGFloat(ring) * 0.22))
            }
        }
        .frame(width: width, height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// What the app is showing: flashcards or notes.
enum AppSection: String, CaseIterable, Identifiable {
    case cards
    case notes

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .cards: "section.cards"
        case .notes: "section.notes"
        }
    }
}

/// The two sections of the app, kept in reach on iPhone.
struct InkeptTabBar: View {
    @Binding var selection: AppSection

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppSection.allCases) { section in
                item(section)
            }
        }
        .padding(4)
        .background { PaperPanel(cornerRadius: 19) }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 3)
        .inkeptReadableWidth(600)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func item(_ section: AppSection) -> some View {
        let chosen = selection == section
        return Button {
            selection = section
        } label: {
            HStack(spacing: 8) {
                Group {
                    switch section {
                    case .cards:
                        StackedCardsDoodle(
                            ink: chosen ? .inkeptInk : .inkeptGraphite,
                            accent: chosen ? .inkeptAccent : .inkeptGraphite,
                            width: 27
                        )
                    case .notes:
                        NotebookDoodle(
                            ink: chosen ? .inkeptInk : .inkeptGraphite,
                            accent: chosen ? .inkeptAccent : .inkeptGraphite,
                            width: 19
                        )
                    }
                }
                .frame(width: 29, height: 24)
                Text(section.title)
                    .font(InkeptTypography.display(19, relativeTo: .body))
                    .foregroundStyle(chosen ? Color.inkeptInk : Color.inkeptGraphite)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background {
                if chosen {
                    let shape = RoundedRectangle(cornerRadius: 15)
                    shape.fill(Color.inkeptAccent.opacity(0.12))
                        .overlay { shape.strokeBorder(Color.inkeptAccent.opacity(0.34), lineWidth: 1) }
                        .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(InkPressStyle())
        .accessibilityLabel(Text(section.title))
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

struct InkeptWordmark: View {
    var compact = false

    var body: some View {
        HStack(spacing: compact ? 4 : 7) {
            ForgetMeNot(colors: .inkept, size: compact ? 37 : 46, lineWeight: 1.65)
                .background(InkPencil.sky.color.opacity(0.13), in: Circle())
            HandwrittenText("inkept", weight: 0.75)
                .font(compact ? InkeptTypography.display(38, relativeTo: .largeTitle) : InkeptTypography.wordmark)
                .foregroundStyle(Color.inkeptInk)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

/// The label of a header action, with a circular outline inside its touch target.
struct InkToolbarIcon: View {
    let kind: InkIconKind
    var isSelected = false

    var body: some View {
        let shape = Circle()
        InkIcon(kind: kind, color: isSelected ? .inkeptAccent : .inkeptInk, size: 20)
            .frame(width: 36, height: 36)
            .background {
                shape.fill(isSelected ? Color.inkeptAccent.opacity(0.1) : .inkeptCardPaper)
                    .overlay { shape.strokeBorder((isSelected ? Color.inkeptAccent : .inkeptInk).opacity(0.2), lineWidth: 1) }
            }
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }
}

/// The top of the sidebar on iPad and the Mac: the wordmark, search and settings, and cards or notes.
struct SidebarHeader: View {
    @Environment(AppState.self) private var appState
    @Binding var section: AppSection
    let searchSelected: Bool
    let onSearch: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 1) {
                InkeptWordmark(compact: true)
                Spacer(minLength: 4)
                Button {
                    appState.showsSettings = false
                    onSearch()
                } label: {
                    InkToolbarIcon(kind: .search, isSelected: searchSelected && !appState.showsSettings)
                }
                .buttonStyle(InkPressStyle())
                .accessibilityLabel(Text("search"))
                Button {
                    withAnimation(.easeOut(duration: 0.18)) { appState.showsSettings.toggle() }
                } label: {
                    InkToolbarIcon(kind: .settings, isSelected: appState.showsSettings)
                }
                .buttonStyle(InkPressStyle())
                .accessibilityLabel(Text("settings"))
            }

            InkChoiceRow(
                selection: Binding(
                    get: { section },
                    set: { section = $0; appState.showsSettings = false }
                ),
                options: AppSection.allCases.map { .init(value: $0, title: Text($0.title)) },
                seed: 7_300
            )
            .padding(.horizontal, -6)
        }
    }
}
