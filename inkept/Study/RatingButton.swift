import SwiftUI

/// One of the four answers, with the real interval it leads to.
struct RatingButton: View {
    let rating: StudyRating
    let interval: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                HandwrittenText(LocalizedStringKey(rating.titleKey))
                    .font(InkeptTypography.control)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.75)
                Text(verbatim: interval)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.inkeptGraphite)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(rating == .again ? Color.inkeptAccent : Color.inkeptInk)
            .padding(.horizontal, 4)
            .padding(.top, 14)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, minHeight: 66)
        }
        .buttonStyle(RatingButtonStyle(rating: rating))
        .overlay(alignment: .topTrailing) {
            if InkeptPlatform.isMac {
                HandwrittenText(verbatim: "\(rating.rawValue)")
                    .font(InkeptTypography.display(13, relativeTo: .caption2))
                    .foregroundStyle(Color.inkeptGraphite.opacity(0.7))
                    .padding(.top, 5)
                    .padding(.trailing, 9)
                    .accessibilityHidden(true)
            }
        }
        .keyboardShortcut(KeyEquivalent(Character("\(rating.rawValue)")), modifiers: [])
        .accessibilityLabel(Text(LocalizedStringKey(rating.titleKey)))
        .accessibilityValue(Text(verbatim: interval))
    }
}

private struct RatingButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let rating: StudyRating

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let shape = RoundedRectangle(cornerRadius: 13)
        configuration.label
            .background {
                shape.fill(Color.inkeptCardPaper)
                    .overlay { shape.fill(tint.opacity(pressed ? 0.22 : 0.09)) }
                    .overlay { shape.strokeBorder(tint.opacity(0.54), lineWidth: 1) }
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .top) {
                Capsule()
                    .fill(tint)
                    .frame(width: 19, height: 2)
                    .padding(.top, 7)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .scaleEffect(pressed && !reduceMotion ? 0.96 : 1)
            .animation(reduceMotion ? nil : .spring(duration: 0.2, bounce: 0.45), value: pressed)
            .contentShape(shape)
    }

    private var tint: Color {
        switch rating {
        case .again: .inkeptAccent
        case .hard: InkPencil.brown.color
        case .good: InkPencil.teal.color
        case .easy: InkPencil.blue.color
        }
    }
}
