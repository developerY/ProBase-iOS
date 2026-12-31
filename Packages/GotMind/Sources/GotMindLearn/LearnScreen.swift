import SwiftUI
import CoreUI
import GotMindModel
import GotMindData

/// Learn hub: today's lesson and word, progress, learning paths and subjects.
///
/// Every lesson ships in the app, so Learn works offline. Expects a `LearnRepository` in the
/// environment.
public struct LearnScreen: View {
    @Environment(LearnRepository.self) private var learn
    private let library = LearnLibrary.bundled

    public init() {}

    public var body: some View {
        let today = Date.now
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                if let lesson = library.lessonOfTheDay(today) {
                    NavigationLink {
                        LessonScreen(lesson: lesson)
                    } label: {
                        TodayLessonCard(lesson: lesson, subject: library.subject(id: lesson.subject),
                                        finished: learn.isFinished(lesson.id))
                    }
                    .buttonStyle(.plain)
                }

                if let word = library.wordOfTheDay(today) {
                    NavigationLink {
                        WordScreen(word: word)
                    } label: {
                        WordCard(word: word)
                    }
                    .buttonStyle(.plain)
                }

                NavigationLink {
                    MyLearningScreen()
                } label: {
                    MyLearningCard(stats: learn.stats, saved: learn.savedLessonIDs.count)
                }
                .buttonStyle(.plain)

                LearnSection("Learning Paths") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 380), spacing: 12)], spacing: 12) {
                        ForEach(library.paths) { path in
                            NavigationLink {
                                PathScreen(path: path)
                            } label: {
                                PathCard(path: path, finished: path.lessons.count(where: learn.isFinished))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                LearnSection("Subjects") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 12)], spacing: 12) {
                        ForEach(library.subjects) { subject in
                            NavigationLink {
                                SubjectScreen(subject: subject)
                            } label: {
                                SubjectTile(subject: subject, lessons: library.lessons(in: subject).count)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding()
            .frame(maxWidth: 960)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Learn")
    }
}

// MARK: - Colors

enum LearnPalette {
    /// Learn's green, matching its card on the front page.
    static let green = Color(light: 0x047857, dark: 0x34D399)
    static let cardTop = Color(hexValue: 0x047857)
    static let cardBottom = Color(hexValue: 0x064E3B)
}

extension LearnSubject {
    /// A color for the subject's icon background. Icons are white on it.
    var tint: Color {
        switch id {
        case "science": .indigo
        case "mind": .pink
        case "nature": .teal
        case "history": .brown
        case "technology": .blue
        case "language": .purple
        case "culture": .green
        case "math": .orange
        case "philosophy": .cyan
        default: .gray
        }
    }
}

extension Color {
    init(hexValue hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }

    /// A color with separate light and dark mode values.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: dynamicColor(light: UIColor(Color(hexValue: light)), dark: UIColor(Color(hexValue: dark))))
    }
}

/// A color that switches between light and dark values.
///
/// The UI modules default to the main actor, but UIKit can ask for the color from SwiftUI's
/// render thread. Building the provider in a `nonisolated` function keeps it free of main-actor
/// checks, which would otherwise crash the app.
private nonisolated func dynamicColor(light: UIColor, dark: UIColor) -> UIColor {
    UIColor { traits in traits.userInterfaceStyle == .dark ? dark : light }
}

// MARK: - Hub pieces

/// A titled group on the Learn hub.
private struct LearnSection<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            content
        }
    }
}

/// A white symbol on a rounded, colored square.
struct SymbolBadge: View {
    let systemImage: String
    let tint: Color
    var size: CGFloat = 44

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(tint.gradient, in: .rect(cornerRadius: size * 0.27))
            .accessibilityHidden(true)
    }
}

private struct TodayLessonCard: View {
    let lesson: Lesson
    let subject: LearnSubject?
    let finished: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("TODAY'S LESSON")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
                Spacer()
                if finished {
                    Label("Finished", systemImage: "checkmark.seal.fill")
                        .font(.caption.weight(.semibold))
                }
            }
            Text(lesson.title)
                .font(.title.bold())
            Text(lesson.question)
                .foregroundStyle(.white.opacity(0.9))
            HStack(spacing: 12) {
                if let subject {
                    Label(subject.title, systemImage: subject.systemImage)
                }
                Label("\(lesson.minutes) min read", systemImage: "clock")
            }
            .font(.subheadline.weight(.medium))
            .padding(.top, 4)
        }
        .foregroundStyle(.white)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [LearnPalette.cardTop, LearnPalette.cardBottom], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: .rect(cornerRadius: 24)
        )
        .overlay(alignment: .topTrailing) {
            if let subject {
                Image(systemName: subject.systemImage)
                    .font(.system(size: 72))
                    .foregroundStyle(.white.opacity(0.12))
                    .padding(16)
                    .offset(y: 24)
                    .accessibilityHidden(true)
            }
        }
        .clipShape(.rect(cornerRadius: 24))
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Opens today's lesson"))
    }
}

private struct WordCard: View {
    let word: LearnWord

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            SymbolBadge(systemImage: "character.book.closed.fill", tint: .purple)
            VStack(alignment: .leading, spacing: 4) {
                Text("Word of the Day")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(word.word).font(.title3.bold())
                    Text(word.pronunciation).font(.subheadline).foregroundStyle(.secondary)
                }
                Text(word.definition)
                    .font(.subheadline)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding()
        .background(.fill.quinary, in: .rect(cornerRadius: 20))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

private struct MyLearningCard: View {
    let stats: LearnStats
    let saved: Int

    var body: some View {
        HStack(spacing: 0) {
            figure("\(stats.finished)", label: "Finished", systemImage: "checkmark.seal")
            Divider().frame(height: 36)
            figure("\(stats.streak)", label: "Day Streak", systemImage: "flame")
            Divider().frame(height: 36)
            figure("\(saved)", label: "Saved", systemImage: "bookmark")
            Image(systemName: "chevron.right")
                .foregroundStyle(.tertiary)
                .padding(.trailing)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 14)
        .background(.fill.quinary, in: .rect(cornerRadius: 20))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("My Learning"))
        .accessibilityValue(Text("\(stats.finished) finished, \(stats.streak) day streak, \(saved) saved"))
    }

    private func figure(_ value: String, label: LocalizedStringKey, systemImage: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.title2.bold()).monospacedDigit()
            Label(label, systemImage: systemImage)
                .font(.caption)
                .foregroundStyle(.secondary)
                .labelStyle(.titleAndIcon)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct PathCard: View {
    let path: LearningPath
    let finished: Int

    var body: some View {
        HStack(spacing: 14) {
            SymbolBadge(systemImage: path.systemImage, tint: LearnPalette.cardTop, size: 52)
            VStack(alignment: .leading, spacing: 6) {
                Text(path.title).font(.headline)
                Text(path.summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                ProgressView(value: Double(finished), total: Double(max(path.lessons.count, 1)))
                    .tint(LearnPalette.green)
                Text("\(finished) of \(path.lessons.count) lessons")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(.fill.quinary, in: .rect(cornerRadius: 20))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

private struct SubjectTile: View {
    let subject: LearnSubject
    let lessons: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SymbolBadge(systemImage: subject.systemImage, tint: subject.tint, size: 40)
            Text(subject.title)
                .font(.headline)
                .multilineTextAlignment(.leading)
            Text("^[\(lessons) lesson](inflect: true)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.fill.quinary, in: .rect(cornerRadius: 20))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Lists

extension View {
    /// Keeps list rows a comfortable reading width on iPad.
    func readableListWidth() -> some View {
        modifier(ReadableListWidth())
    }
}

private struct ReadableListWidth: ViewModifier {
    @Environment(\.horizontalSizeClass) private var sizeClass

    func body(content: Content) -> some View {
        if sizeClass == .regular {
            content.contentMargins(.horizontal, 120, for: .scrollContent)
        } else {
            // Keep the system's usual list insets on iPhone.
            content
        }
    }
}

/// A lesson in a list, with its finished and saved state.
struct LessonRow: View {
    let lesson: Lesson
    var number: Int?
    @Environment(LearnRepository.self) private var learn

    var body: some View {
        let finished = learn.isFinished(lesson.id)
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(finished ? AnyShapeStyle(LearnPalette.green) : AnyShapeStyle(.fill.tertiary))
                if finished {
                    Image(systemName: "checkmark").font(.footnote.bold()).foregroundStyle(.white)
                } else if let number {
                    Text("\(number)").font(.footnote.bold()).foregroundStyle(.secondary)
                } else {
                    Image(systemName: "book").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .frame(width: 30, height: 30)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(lesson.title).font(.headline)
                Text("\(lesson.minutes) min read").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if learn.isSaved(lesson.id) {
                Image(systemName: "bookmark.fill")
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(Text("Saved"))
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(finished ? Text("Finished") : Text(""))
    }
}

/// The lessons in a path, in order, with progress.
struct PathScreen: View {
    let path: LearningPath
    @Environment(LearnRepository.self) private var learn
    private let library = LearnLibrary.bundled

    var body: some View {
        let lessons = library.lessons(in: path)
        let finished = lessons.count { learn.isFinished($0.id) }
        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Text(path.summary)
                    ProgressView(value: Double(finished), total: Double(max(lessons.count, 1)))
                        .tint(LearnPalette.green)
                    Text(finished == lessons.count && !lessons.isEmpty
                         ? "You finished this path."
                         : "\(finished) of \(lessons.count) lessons finished")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
            Section("Lessons") {
                ForEach(Array(lessons.enumerated()), id: \.element.id) { index, lesson in
                    NavigationLink {
                        LessonScreen(lesson: lesson, path: path)
                    } label: {
                        LessonRow(lesson: lesson, number: index + 1)
                    }
                }
            }
        }
        .readableListWidth()
        .navigationTitle(path.title)
    }
}

/// Every lesson in a subject.
struct SubjectScreen: View {
    let subject: LearnSubject
    private let library = LearnLibrary.bundled

    var body: some View {
        List {
            Section {
                ForEach(library.lessons(in: subject)) { lesson in
                    NavigationLink {
                        LessonScreen(lesson: lesson)
                    } label: {
                        LessonRow(lesson: lesson)
                    }
                }
            } footer: {
                Text(subject.subtitle)
            }
        }
        .readableListWidth()
        .navigationTitle(subject.title)
    }
}

/// Today's word in full, with the other words below.
struct WordScreen: View {
    let word: LearnWord
    private let library = LearnLibrary.bundled

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(word.word).font(.largeTitle.bold())
                    HStack(spacing: 8) {
                        Text(word.pronunciation)
                        Text(word.partOfSpeech).italic()
                    }
                    .foregroundStyle(.secondary)
                    Text(word.definition)
                        .font(.title3)
                        .padding(.top, 4)
                }
                .padding(.vertical, 6)
                .accessibilityElement(children: .combine)
            }
            Section("Example") {
                Text(word.example).italic()
            }
            Section("Origin") {
                Text(word.origin)
            }
            Section("More Words") {
                ForEach(library.words.filter { $0.id != word.id }) { other in
                    NavigationLink {
                        WordScreen(word: other)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(other.word).font(.headline)
                            Text(other.definition)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                }
            }
        }
        .readableListWidth()
        .navigationTitle("Word of the Day")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Totals, saved lessons and finished lessons, with a way to start over.
struct MyLearningScreen: View {
    @Environment(LearnRepository.self) private var learn
    @State private var confirmingReset = false
    private let library = LearnLibrary.bundled

    var body: some View {
        let stats = learn.stats
        let saved = learn.savedLessonIDs.compactMap(library.lesson(id:))
        let finished = learn.finishedLessonIDs.compactMap(library.lesson(id:))
        List {
            Section {
                HStack(spacing: 12) {
                    StatTile("Finished", value: "\(stats.finished)", systemImage: "checkmark.seal")
                    StatTile("Streak", value: String(AttributedString(localized: "^[\(stats.streak) day](inflect: true)").characters), systemImage: "flame")
                }
                StatTile("Knowledge Checks Right", value: "\(stats.correctAnswers) of \(learn.progress.values.count { $0.answeredCorrectly != nil })",
                         systemImage: "checkmark.circle")
            }
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))

            Section("Saved") {
                if saved.isEmpty {
                    Text("Tap the bookmark in a lesson to save it for later.")
                        .foregroundStyle(.secondary)
                }
                ForEach(saved) { lesson in
                    NavigationLink { LessonScreen(lesson: lesson) } label: { LessonRow(lesson: lesson) }
                }
            }

            Section("Finished") {
                if finished.isEmpty {
                    Text("Lessons you finish show up here.")
                        .foregroundStyle(.secondary)
                }
                ForEach(finished) { lesson in
                    NavigationLink { LessonScreen(lesson: lesson) } label: { LessonRow(lesson: lesson) }
                }
            }

            if !learn.progress.isEmpty {
                Section {
                    Button("Reset Learning Progress", role: .destructive) { confirmingReset = true }
                        .confirmationDialog("Reset learning progress?", isPresented: $confirmingReset, titleVisibility: .visible) {
                            Button("Reset Progress", role: .destructive) { learn.deleteAll() }
                        } message: {
                            Text("This clears finished and saved lessons and your streak. It can't be undone.")
                        }
                } footer: {
                    Text("Your progress is saved only on this device.")
                }
            }
        }
        .readableListWidth()
        .navigationTitle("My Learning")
    }
}

#Preview {
    NavigationStack { LearnScreen() }
        .environment(LearnRepository.preview())
}
