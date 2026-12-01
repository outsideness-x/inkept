import SwiftUI

enum FlashcardSurfaceStyle {
    case compact
    case regular
    case study
    case export

    var padding: EdgeInsets {
        switch self {
        case .compact: EdgeInsets(top: 14, leading: 18, bottom: 16, trailing: 18)
        case .regular: EdgeInsets(top: 20, leading: 22, bottom: 24, trailing: 22)
        case .study: EdgeInsets(top: 24, leading: 26, bottom: 28, trailing: 26)
        case .export: EdgeInsets(top: 26, leading: 28, bottom: 30, trailing: 28)
        }
    }

    var cornerRadius: CGFloat {
        switch self {
        case .compact: 12
        case .regular, .study, .export: 16
        }
    }

    var pen: InkPen {
        switch self {
        case .compact: .fine
        case .regular, .study, .export: .pen
        }
    }

    /// Where the card underneath peeks out.
    var underneath: CGSize {
        switch self {
        case .compact: CGSize(width: 3.5, height: 5)
        case .regular: CGSize(width: 4, height: 6)
        case .study, .export: CGSize(width: 5, height: 8)
        }
    }
}

/// An index card with its paper edges visible underneath.
struct FlashcardSurface<Content: View>: View {
    let seed: Int
    let style: FlashcardSurfaceStyle
    let accent: Color
    private let content: Content

    init(
        seed: Int,
        style: FlashcardSurfaceStyle = .regular,
        accent: Color = .inkeptAccent,
        @ViewBuilder content: () -> Content
    ) {
        self.seed = seed
        self.style = style
        self.accent = accent
        self.content = content()
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(style.padding)
            .background {
                paper.allowsHitTesting(false)
            }
            .contentShape(RoundedRectangle(cornerRadius: style.cornerRadius))
            .padding(.trailing, style.underneath.width)
            .padding(.bottom, style.underneath.height)
    }

    @ViewBuilder
    private var paper: some View {
        let shape = RoundedRectangle(cornerRadius: style.cornerRadius)
        if style == .export {
            ZStack {
                InkHatch(seed: seed ^ 0x3C1, spacing: 4.6)
                    .fill(Color.inkeptAccent.opacity(0.45))
                    .clipShape(InkPatch(seed: seed ^ 0x3C2, cornerRadius: style.cornerRadius))
                    .offset(style.underneath)
                InkBox(seed: seed, cornerRadius: style.cornerRadius, registration: CGSize(width: 0.8, height: 1.1))
            }
        } else {
            ZStack {
                shape.fill(Color.inkeptCardPaper)
                    .overlay { shape.fill(accent.opacity(0.22)) }
                    .overlay { shape.strokeBorder(accent.opacity(0.5), lineWidth: 1) }
                    .offset(style.underneath)
                if style == .study {
                    shape.fill(Color.inkeptCardPaper)
                        .overlay { shape.strokeBorder(Color.inkeptInk.opacity(0.22), lineWidth: 1) }
                        .offset(x: style.underneath.width * 0.45, y: style.underneath.height * 0.5)
                }
                shape.fill(Color.inkeptCardPaper)
                InkRoundedRect(seed: seed, cornerRadius: style.cornerRadius, pen: style.pen)
                    .fill(Color.inkeptInk.opacity(style == .compact ? 0.5 : 0.88))
            }
        }
    }
}

/// The small pencil label in the corner of a card.
struct FlashcardSideLabel: View {
    let title: LocalizedStringKey
    var accent: Color = .inkeptGraphite

    var body: some View {
        HandwrittenText(title)
            .font(InkeptTypography.note)
            .foregroundStyle(accent)
    }
}
