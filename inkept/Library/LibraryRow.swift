import SwiftUI

/// A subject or deck on the page: its name, and how much of it is waiting. A subject wears its icon in front.
struct LibraryRow: View {
    let title: String
    let dueCount: Int
    let totalCount: Int
    /// Tighter type for the sidebar of the split layout.
    var compact = false
    /// Subjects keep a place for an icon; decks don't have one.
    var icon: Icon = .none

    enum Icon {
        case none
        case subject(String?)
    }

    var body: some View {
        HStack(alignment: .center, spacing: compact ? 9 : 12) {
            let size: CGFloat = compact ? 34 : 48
            Group {
                switch icon {
                case .subject(let chosen):
                    SubjectIconSlot(icon: chosen, fallback: .card, size: compact ? 26 : 36)
                case .none:
                    StackedCardsDoodle(width: compact ? 24 : 32)
                }
            }
            .frame(width: size, height: size)
            .background(Color.inkeptInk.opacity(0.045), in: RoundedRectangle(cornerRadius: compact ? 9 : 11))

            VStack(alignment: .leading, spacing: compact ? 4 : 6) {
                HandwrittenText(verbatim: title, weight: 0.3)
                    .font(compact ? InkeptTypography.control : InkeptTypography.rowTitle)
                    .foregroundStyle(Color.inkeptInk)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 7) {
                        total.fixedSize(horizontal: true, vertical: false)
                        if dueCount > 0 { due.fixedSize(horizontal: true, vertical: false) }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        total
                        if dueCount > 0 { due }
                    }
                }
                .font(.caption)
                .monospacedDigit()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, compact ? 9 : 13)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var total: some View {
        Text("count.cards \(totalCount)")
            .foregroundStyle(Color.inkeptGraphite)
    }

    private var due: some View {
        Text("count.due \(dueCount)")
            .foregroundStyle(Color.inkeptAccent)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Color.inkeptAccent.opacity(0.09), in: RoundedRectangle(cornerRadius: 6))
    }
}

/// Dims a row while it's pressed, the way a page darkens under a finger.
struct InkRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        InkRowBody(configuration: configuration)
    }
}

private struct InkRowBody: View {
    let configuration: ButtonStyleConfiguration
    @State private var isHovered = false

    var body: some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.5 : (isHovered ? 0.78 : 1))
            .animation(.easeOut(duration: configuration.isPressed ? 0.05 : 0.2), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.12), value: isHovered)
            .onHover { isHovered = $0 }
    }
}

/// A row in the sidebar. Selection and hover leave a wash on the paper.
struct SidebarRowStyle: ButtonStyle {
    var isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        SidebarRowBody(configuration: configuration, isSelected: isSelected)
    }
}

private struct SidebarRowBody: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let configuration: ButtonStyleConfiguration
    let isSelected: Bool
    @State private var isHovered = false

    var body: some View {
        configuration.label
            .background {
                if isSelected {
                    PaperPanel(cornerRadius: 12, wash: Color.inkeptAccent.opacity(0.09))
                } else if isHovered || configuration.isPressed {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.inkeptInk.opacity(configuration.isPressed ? 0.08 : 0.045))
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .leading) {
                if isSelected {
                    Capsule().fill(Color.inkeptAccent)
                        .frame(width: 2, height: 16)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1)
            .animation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0.3), value: isSelected)
            .animation(.easeOut(duration: 0.12), value: isHovered)
            .contentShape(Rectangle())
            .onHover { isHovered = $0 }
    }
}

extension Array where Element == Flashcard {
    /// Reviews that fall due before the end of today.
    func dueTodayCount(now: Date = .now) -> Int {
        let calendar = Calendar.current
        let endOfToday = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        return count { $0.state != .new && $0.due < endOfToday }
    }
}
