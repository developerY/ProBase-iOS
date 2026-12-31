import SwiftUI
import GotMindModel
import GotMindData

/// One lesson: the question, key points, a knowledge check and a Finish button.
struct LessonScreen: View {
    let lesson: Lesson
    /// The path the lesson was opened from, to offer the next lesson in it.
    var path: LearningPath?

    @Environment(LearnRepository.self) private var learn
    private let library = LearnLibrary.bundled

    var body: some View {
        let subject = library.subject(id: lesson.subject)
        let saved = learn.isSaved(lesson.id)
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header(subject)
                keyPoints
                KnowledgeCheckView(check: lesson.check) { correct in
                    learn.answer(lesson.id, correctly: correct)
                }
                finishArea
            }
            .padding()
            .padding(.bottom, 24)
            // Keep lines a comfortable length on iPad.
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(lesson.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(saved ? "Remove from Saved" : "Save for Later",
                       systemImage: saved ? "bookmark.fill" : "bookmark") {
                    learn.toggleSaved(lesson.id)
                }
                .contentTransition(.symbolEffect(.replace))
                .sensoryFeedback(.selection, trigger: saved)
            }
        }
    }

    private func header(_ subject: LearnSubject?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                if let subject {
                    SymbolBadge(systemImage: subject.systemImage, tint: subject.tint, size: 28)
                    Text(subject.title)
                }
                Text("·").accessibilityHidden(true)
                Text("\(lesson.minutes) min read")
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .combine)

            Text(lesson.title)
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)

            Text(lesson.question)
                .font(.title3)
                .italic()
                .padding(.leading, 14)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(LearnPalette.green)
                        .frame(width: 4)
                }
                .padding(.top, 4)
        }
    }

    private var keyPoints: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Key Points")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(lesson.points.enumerated()), id: \.offset) { index, point in
                HStack(alignment: .top, spacing: 14) {
                    Text("\(index + 1)")
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(LearnPalette.cardTop, in: .circle)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(point.title).font(.headline)
                        Text(point.body).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder
    private var finishArea: some View {
        let finished = learn.isFinished(lesson.id)
        let next = path.flatMap { library.lesson(after: lesson, in: $0) }
        VStack(spacing: 14) {
            if finished {
                Label("Lesson Finished", systemImage: "checkmark.seal.fill")
                    .font(.headline)
                    .foregroundStyle(LearnPalette.green)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(LearnPalette.green.opacity(0.12), in: .capsule)
                    .transition(.scale.combined(with: .opacity))
            } else {
                Button {
                    withAnimation(.snappy) { learn.finish(lesson.id) }
                } label: {
                    Text("Finish Lesson")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(LearnPalette.cardTop)
            }

            if finished, let next, let path {
                NavigationLink {
                    LessonScreen(lesson: next, path: path)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Next in \(path.title)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(next.title).font(.headline)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                    .padding()
                    .background(.fill.quinary, in: .rect(cornerRadius: 16))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .sensoryFeedback(.success, trigger: finished) { old, new in !old && new }
    }
}

/// A multiple-choice question. Picking a choice reveals the answer and the explanation.
struct KnowledgeCheckView: View {
    let check: KnowledgeCheck
    /// Called once, with whether the first pick was right.
    let answered: (Bool) -> Void

    @State private var picked: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Knowledge Check", systemImage: "questionmark.bubble.fill")
                .font(.title2.bold())
                .labelStyle(.titleOnly)
                .accessibilityAddTraits(.isHeader)
            Text(check.question)
                .font(.headline)

            ForEach(Array(check.choices.enumerated()), id: \.offset) { index, choice in
                Button {
                    guard picked == nil else { return }
                    withAnimation(.snappy) { picked = index }
                    answered(index == check.answer)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: symbol(for: index))
                            .font(.title3)
                            .foregroundStyle(color(for: index))
                            .accessibilityHidden(true)
                        Text(choice)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .padding()
                    .background(background(for: index), in: .rect(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(color(for: index).opacity(picked == nil ? 0.25 : 0.6)))
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                // Not `.disabled`, which would grey out the answer text after choosing.
                .allowsHitTesting(picked == nil)
                .accessibilityValue(value(for: index))
            }

            if let picked {
                let right = picked == check.answer
                VStack(alignment: .leading, spacing: 6) {
                    Text(right ? "That's right!" : "Not quite.")
                        .font(.headline)
                        .foregroundStyle(right ? LearnPalette.green : .orange)
                    Text(check.explanation)
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.fill.quinary, in: .rect(cornerRadius: 14))
                .transition(.opacity.combined(with: .move(edge: .top)))
                .accessibilityElement(children: .combine)
            }
        }
        .sensoryFeedback(trigger: picked) { _, new in
            guard let new else { return nil }
            return new == check.answer ? .success : .error
        }
    }

    private func symbol(for index: Int) -> String {
        guard let picked else { return "circle" }
        if index == check.answer { return "checkmark.circle.fill" }
        return index == picked ? "xmark.circle.fill" : "circle"
    }

    private func color(for index: Int) -> Color {
        guard let picked else { return .secondary }
        if index == check.answer { return LearnPalette.green }
        return index == picked ? .orange : .secondary
    }

    private func background(for index: Int) -> AnyShapeStyle {
        guard picked != nil, index == check.answer || index == picked else { return AnyShapeStyle(.fill.quinary) }
        return AnyShapeStyle(color(for: index).opacity(0.12))
    }

    private func value(for index: Int) -> Text {
        guard let picked else { return Text("") }
        if index == check.answer { return Text("Correct answer") }
        return index == picked ? Text("Your answer, not correct") : Text("")
    }
}

#Preview {
    let library = LearnLibrary.bundled
    NavigationStack {
        LessonScreen(lesson: library.lessons[0], path: library.paths[0])
    }
    .environment(LearnRepository.preview())
}
