import SwiftUI

/// A sheet torn from a notebook: ruled, with the red margin down the left. Notes are pages; cards are index cards.
struct NotePageSurface<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 31)
            .padding(.trailing, 18)
            .padding(.vertical, 15)
            .background {
                PaperPanel(cornerRadius: 12)
                    .overlay { rules }
                    .allowsHitTesting(false)
            }
    }

    private var rules: some View {
        Canvas { context, size in
            guard size.width > 38, size.height > 18 else { return }
            var lines = Path()
            for y in stride(from: 27.0, to: size.height - 7, by: 22) {
                lines.move(to: CGPoint(x: 19, y: y))
                lines.addLine(to: CGPoint(x: size.width - 9, y: y))
            }
            context.stroke(lines, with: .color(Color.inkeptGraphite.opacity(0.13)), lineWidth: 0.6)
            let margin = Path { path in
                path.move(to: CGPoint(x: 19, y: 7))
                path.addLine(to: CGPoint(x: 19, y: size.height - 7))
            }
            context.stroke(margin, with: .color(Color.inkeptAccent.opacity(0.42)), lineWidth: 1)
        }
        .accessibilityHidden(true)
    }
}

/// A note in a list: its title, the first thing it says, its tags and when it was last touched.
struct NoteRow: View {
    let note: NoteSummary
    var showsFolder = false
    /// The icon of the subject the note sits in, shown with its folder.
    var folderIcon: String?

    var body: some View {
        NotePageSurface {
            VStack(alignment: .leading, spacing: 5) {
                if showsFolder, !note.folderPath.isEmpty {
                    HStack(spacing: 6) {
                        if let icon = SubjectIcon.named(folderIcon) {
                            SubjectIconView(icon: icon, size: 18)
                        }
                        HandwrittenText(verbatim: note.folderPath.replacingOccurrences(of: "/", with: " / "))
                            .font(InkeptTypography.caption)
                            .foregroundStyle(Color.inkeptGraphite)
                            .lineLimit(1)
                    }
                }
                HandwrittenText(verbatim: note.title, weight: 0.3)
                    .font(InkeptTypography.display(23, relativeTo: .title3))
                    .foregroundStyle(Color.inkeptInk)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                if !note.snippet.isEmpty {
                    Text(verbatim: note.snippet)
                        .font(.subheadline)
                        .foregroundStyle(Color.inkeptGraphite)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                FlowLayout(spacing: 7, lineSpacing: 4) {
                    Text(verbatim: note.isDownloaded ? InkeptFormatters.noteDate(note.modified) : String(localized: "notes.downloading"))
                        .foregroundStyle(Color.inkeptGraphite)
                    ForEach(note.tags.prefix(3), id: \.self) { tag in
                        Text(verbatim: "#\(tag)")
                            .foregroundStyle(Color.inkeptAccent)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                .font(.caption)
                .padding(.top, 4)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// A tag written in red pencil, loosely circled when chosen.
struct TagChip: View {
    let tag: String
    var count: Int?
    var isSelected = false

    var body: some View {
        HStack(spacing: 4) {
            HandwrittenText(verbatim: "#\(tag)")
                .foregroundStyle(isSelected ? Color.inkeptInk : Color.inkeptAccent)
            if let count {
                HandwrittenText(verbatim: "\(count)")
                    .foregroundStyle(Color.inkeptGraphite)
            }
        }
        .font(InkeptTypography.note)
        .lineLimit(1)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background {
            if isSelected {
                InkEllipse(seed: tag.inkSeed, pen: .fine)
                    .fill(Color.inkeptAccent)
                    .allowsHitTesting(false)
                    .padding(.horizontal, -2)
            } else {
                InkPatch(seed: tag.inkSeed, cornerRadius: 12)
                    .fill(Color.inkeptAccent.opacity(0.07))
                    .allowsHitTesting(false)
            }
        }
        .contentShape(Rectangle())
    }
}

/// Lays chips out in lines, wrapping like words.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let height = rows.last.map { $0.y + $0.height } ?? 0
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for item in row.items {
                subviews[item.index].place(at: CGPoint(x: x, y: bounds.minY + row.y), proposal: ProposedViewSize(item.size))
                x += item.size.width + spacing
            }
        }
    }

    private struct Row {
        var items: [(index: Int, size: CGSize)] = []
        var y: CGFloat = 0
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for index in subviews.indices {
            var size = subviews[index].sizeThatFits(.unspecified)
            if size.width > width {
                size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
                size.width = min(size.width, width)
            }
            let needed = current.items.isEmpty ? size.width : current.width + spacing + size.width
            if needed > width, !current.items.isEmpty {
                rows.append(current)
                current = Row(y: current.y + current.height + lineSpacing)
            }
            current.width = current.items.isEmpty ? size.width : current.width + spacing + size.width
            current.height = max(current.height, size.height)
            current.items.append((index, size))
        }
        if !current.items.isEmpty { rows.append(current) }
        return rows
    }
}
