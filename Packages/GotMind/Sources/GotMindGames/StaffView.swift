import SwiftUI
import GotMindModel

/// A treble staff showing a MindWave sequence as written notes.
struct StaffView: View {
    struct Entry: Hashable {
        enum Style: Hashable {
            /// Shown in black (or white in dark mode).
            case normal
            /// The note playing right now, in its pad's color.
            case current
            /// Not played back yet: a small dot, so you can see how many notes are left.
            case pending
            /// After a mistake: the note that was expected, and the one tapped instead.
            case expected
            case wrong
        }

        /// Position in the sequence.
        let index: Int
        let node: Int
        let style: Style
    }

    let entries: [Entry]
    /// The sequence position to keep in view when the notes don't all fit.
    let focusIndex: Int

    private let lineGap: CGFloat = 9
    private let clefWidth: CGFloat = 48
    private let preferredSpacing: CGFloat = 26
    private let minimumSpacing: CGFloat = 18

    var body: some View {
        Canvas { context, size in
            draw(in: &context, size: size)
        }
        .frame(height: lineGap * 10)
        .accessibilityElement()
        .accessibilityLabel(Text("Staff"))
        .accessibilityValue(Text(spokenNotes))
    }

    private var spokenNotes: String {
        let written = entries.filter { $0.style != .pending && $0.style != .wrong }
            .map { MindWaveGame.noteName(of: $0.node) }
            .formatted(.list(type: .and, width: .narrow))
        let pending = entries.count { $0.style == .pending }
        switch (written.isEmpty, pending) {
        case (true, 0): return String(localized: "No notes yet")
        case (true, _): return String(localized: "\(pending) notes to play")
        case (false, 0): return written
        default: return String(localized: "\(written), then \(pending) more")
        }
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let middle = size.height / 2
        // The five lines, E4 (bottom) to F5 (top).
        let bottomLine = middle + 2 * lineGap
        for line in 0..<5 {
            let y = bottomLine - CGFloat(line) * lineGap
            context.stroke(Path { $0.move(to: CGPoint(x: 0, y: y)); $0.addLine(to: CGPoint(x: size.width, y: y)) },
                           with: .color(.secondary), lineWidth: 1)
        }

        context.draw(
            Text(verbatim: "𝄞").font(.system(size: lineGap * 7.4)).foregroundStyle(.primary),
            at: CGPoint(x: clefWidth / 2, y: middle + lineGap * 0.4)
        )

        // Fit every note if possible; otherwise show the page of notes around `focusIndex`.
        let count = (entries.map(\.index).max() ?? -1) + 1
        let available = size.width - clefWidth - 8
        let spacing = max(minimumSpacing, min(preferredSpacing, available / CGFloat(max(count, 1))))
        let perPage = max(1, Int(available / spacing))
        let firstIndex = count <= perPage ? 0 : (focusIndex / perPage) * perPage

        for entry in entries where entry.index >= firstIndex && entry.index < firstIndex + perPage {
            let x = clefWidth + (CGFloat(entry.index - firstIndex) + 0.5) * spacing
            let position = MindWaveGame.staffPosition(of: entry.node)
            let y = bottomLine - CGFloat(position.step - 2) * lineGap / 2

            if entry.style == .pending {
                let dot = CGRect(x: x - 2.5, y: middle - 2.5, width: 5, height: 5)
                context.fill(Path(ellipseIn: dot), with: .color(.secondary.opacity(0.6)))
                continue
            }

            let color: Color = switch entry.style {
            case .current: Pad.color(of: entry.node)
            case .expected: .green
            case .wrong: .red
            default: .primary
            }

            // Middle C and C♯ sit on a ledger line below the staff.
            if position.step <= 0 {
                let ledgerY = bottomLine + lineGap
                context.stroke(Path { $0.move(to: CGPoint(x: x - 9, y: ledgerY)); $0.addLine(to: CGPoint(x: x + 9, y: ledgerY)) },
                               with: .color(.primary), lineWidth: 1)
            }

            // An oval note head, tilted like engraved music.
            let head = Path(ellipseIn: CGRect(x: -5.5, y: -4, width: 11, height: 8))
                .applying(CGAffineTransform(rotationAngle: -0.35))
                .applying(CGAffineTransform(translationX: x, y: y))
            context.fill(head, with: .color(color))

            // Stems go up below the middle line and down from it upward.
            let stemUp = position.step < 6
            let stemX = stemUp ? x + 5 : x - 5
            let stemEnd = stemUp ? y - lineGap * 3.3 : y + lineGap * 3.3
            context.stroke(Path { $0.move(to: CGPoint(x: stemX, y: y)); $0.addLine(to: CGPoint(x: stemX, y: stemEnd)) },
                           with: .color(color), lineWidth: 1.4)

            if position.isSharp {
                context.draw(Text(verbatim: "♯").font(.system(size: lineGap * 1.8, weight: .semibold)).foregroundStyle(color),
                             at: CGPoint(x: x - 11, y: y))
            }
        }
    }
}

#Preview {
    let notes = [11, 11, 10, 8, 8, 10, 11, 13, 15, 0, 6]
    StaffView(entries: notes.enumerated().map { .init(index: $0.offset, node: $0.element, style: $0.offset == 3 ? .current : .normal) },
              focusIndex: 0)
        .padding()
}
