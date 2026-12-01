import SwiftUI

/// A framed piece of paper for a group of rows or controls.
struct PaperPanel: View {
    var cornerRadius: CGFloat = 18
    var wash: Color? = nil

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        shape.fill(Color.inkeptCardPaper)
            .overlay {
                if let wash { shape.fill(wash) }
            }
            .overlay { shape.strokeBorder(Color.inkeptInk.opacity(0.14), lineWidth: 1) }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// A page title written on, with a red swash under it, and the subject's icon in front of it if it has one.
struct ScreenTitle: View {
    let title: String
    var icon: String?
    /// Tapping the icon, to change it.
    var onIcon: (() -> Void)?

    init(title: String, icon: String? = nil, onIcon: (() -> Void)? = nil) {
        self.title = title
        self.icon = icon
        self.onIcon = onIcon
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if let chosen = SubjectIcon.named(icon) {
                Button { onIcon?() } label: {
                    SubjectIconView(icon: chosen, size: 42)
                        .contentShape(Rectangle())
                }
                .buttonStyle(InkPressStyle())
                .disabled(onIcon == nil)
                .padding(.top, 2)
                .accessibilityLabel(Text("icon.title"))
                .accessibilityValue(Text(verbatim: chosen.name))
                .transition(.scale(scale: 0.5).combined(with: .opacity))
            }
            VStack(alignment: .leading, spacing: 0) {
                HandwrittenText(verbatim: title, weight: 0.7)
                    .font(InkeptTypography.pageTitle)
                    .foregroundStyle(Color.inkeptInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                TitleSwash(seed: title.inkSeed)
                    .inkWritesOn(duration: 0.3, delay: writingTime * 0.8)
            }
            .inkWritesOn(duration: writingTime)
        }
        .animation(.spring(duration: 0.35, bounce: 0.3), value: icon)
    }

    private var writingTime: Double {
        min(max(Double(title.count) * 0.045, 0.3), 0.8)
    }
}

/// Two index cards, one on top of the other.
struct StackedCardsDoodle: View {
    var ink: Color = .inkeptInk
    var accent: Color = .inkeptAccent
    var paper: Color = .inkeptCardPaper
    var width: CGFloat = 58

    var body: some View {
        let height = width * 0.78
        let pen = InkPen.pen.scaled(by: max(width / 58, 0.6))
        ZStack {
            card(seed: 5_801, pen: pen, color: ink)
                .frame(width: width * 0.7, height: height * 0.6)
                .rotationEffect(.degrees(-8))
                .offset(x: -width * 0.1, y: -height * 0.14)
            card(seed: 5_802, pen: pen, color: accent)
                .frame(width: width * 0.7, height: height * 0.6)
                .rotationEffect(.degrees(5))
                .offset(x: width * 0.1, y: height * 0.12)
        }
        .frame(width: width, height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func card(seed: Int, pen: InkPen, color: Color) -> some View {
        ZStack {
            InkPatch(seed: seed, cornerRadius: width * 0.07)
                .fill(paper)
            InkRoundedRect(seed: seed, cornerRadius: width * 0.07, pen: pen)
                .ink(color)
        }
    }
}

/// An empty page with one thing to do on it.
struct QuietEmptyState: View {
    let title: LocalizedStringKey
    let actionTitle: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            StackedCardsDoodle(width: 85)
                .frame(width: 105, height: 105)
                .background(InkPencil.sky.color.opacity(0.13), in: Circle())
            HandwrittenText(title)
                .font(InkeptTypography.sectionTitle)
                .foregroundStyle(Color.inkeptInk)
                .multilineTextAlignment(.center)
            Button(action: action) {
                HandwrittenText(actionTitle)
            }
            .buttonStyle(InkButtonStyle(kind: .secondary, seed: 17))
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 18)
        .padding(.vertical, 24)
        .background { PaperPanel(wash: InkPencil.sky.color.opacity(0.04)) }
    }
}

extension View {
    /// Keeps lines of hand-drawn content a comfortable length on wide screens.
    func inkeptReadableWidth(_ width: CGFloat = 640) -> some View {
        frame(maxWidth: width)
            .frame(maxWidth: .infinity)
    }
}
