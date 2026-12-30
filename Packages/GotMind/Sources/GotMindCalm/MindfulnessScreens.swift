import Charts
import SwiftUI
import GotMindModel
import GotMindData

/// Short mindfulness exercises.
struct MindfulnessScreen: View {
    var body: some View {
        List(MindfulnessExercise.library) { exercise in
            NavigationLink {
                MindfulnessExerciseScreen(exercise: exercise)
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: exercise.systemImage)
                        .font(.title3)
                        .foregroundStyle(ZenPalette.accent)
                        .frame(width: 40, height: 40)
                        .background(ZenPalette.accent.opacity(0.12), in: .rect(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(exercise.title).font(.headline)
                        Text(exercise.summary).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .navigationTitle("Mindfulness")
    }
}

/// One exercise, a step at a time, at your own pace.
struct MindfulnessExerciseScreen: View {
    let exercise: MindfulnessExercise
    @Environment(ZenRepository.self) private var history
    @State private var step = 0
    @State private var startedAt = Date.now
    @State private var finished = false

    var body: some View {
        VStack(spacing: 24) {
            ProgressView(value: Double(step + 1), total: Double(exercise.steps.count))
                .tint(ZenPalette.accent)
                .accessibilityLabel(Text("Step \(step + 1) of \(exercise.steps.count)"))

            Spacer()

            VStack(spacing: 16) {
                Text(exercise.steps[step].title)
                    .font(.title.bold())
                    .multilineTextAlignment(.center)
                Text(exercise.steps[step].body)
                    .font(.title3)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
            .id(step)
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .move(edge: .leading).combined(with: .opacity)))
            .frame(maxWidth: 520)

            Spacer()
        }
        .padding()
        .opacity(finished ? 0 : 1)
        .accessibilityHidden(finished)
        .overlay {
            if finished {
                SessionDoneCard(title: "Nicely Done",
                                detail: Text("Take this calm with you into the rest of your day.")) {
                    finished = false
                    step = 0
                    startedAt = .now
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if !finished {
                GlassEffectContainer {
                    HStack(spacing: 12) {
                        Button("Back", systemImage: "chevron.left") {
                            withAnimation { step -= 1 }
                        }
                        .buttonStyle(.glass)
                        .disabled(step == 0)

                        if step < exercise.steps.count - 1 {
                            Button {
                                withAnimation { step += 1 }
                            } label: {
                                Label("Next", systemImage: "chevron.right")
                                    .labelStyle(.titleAndIcon)
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.glassProminent)
                            .tint(ZenPalette.button)
                        } else {
                            Button {
                                history.record(ZenSession(activity: .mindfulness, title: exercise.title,
                                                          date: startedAt, duration: Date.now.timeIntervalSince(startedAt)))
                                withAnimation { finished = true }
                            } label: {
                                Label("Finish", systemImage: "checkmark").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.glassProminent)
                            .tint(ZenPalette.button)
                        }
                    }
                    .controlSize(.large)
                }
                .padding()
            }
        }
        .navigationTitle(exercise.title)
        .navigationBarTitleDisplayMode(.inline)
        .animation(.snappy, value: finished)
    }
}

/// A gentle look back at practice. No streaks and no pressure.
struct ZenProgressScreen: View {
    @Environment(ZenRepository.self) private var history
    @State private var confirmingClear = false

    var body: some View {
        let stats = history.stats
        List {
            Section {
                HStack(spacing: 12) {
                    StatBlock(value: stats.totalMinutes.formatted(), label: "Minutes")
                    StatBlock(value: stats.sessionCount.formatted(), label: "Sessions")
                    StatBlock(value: stats.favorite?.title ?? "–", label: "Favorite",
                              spoken: stats.favorite == nil ? String(localized: "None yet") : nil)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            } footer: {
                Text("Every minute counts, and missing a day is fine. There are no streaks here.")
            }

            Section("This Week") {
                Chart(stats.lastSevenDays) { day in
                    BarMark(x: .value("Day", day.date, unit: .day), y: .value("Minutes", day.minutes))
                        .foregroundStyle(ZenPalette.accent.gradient)
                        .cornerRadius(4)
                        .accessibilityLabel(Text(day.date, format: .dateTime.weekday(.wide)))
                        .accessibilityValue(Text("^[\(Int(day.minutes.rounded())) minute](inflect: true)"))
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) { _ in
                        AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
                    }
                }
                .chartYAxisLabel("min")
                .frame(height: 160)
                .padding(.vertical, 6)
            }

            Section("Recent") {
                if history.sessions.isEmpty {
                    Text("Sessions you finish appear here.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(history.sessions.prefix(30)) { session in
                        HStack(spacing: 12) {
                            Image(systemName: session.activity.systemImage)
                                .foregroundStyle(ZenPalette.accent)
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(session.title).font(.headline)
                                Text(dayAndTime(session.date))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(Duration.seconds(session.duration), format: .units(allowed: [.minutes, .seconds], width: .abbreviated, maximumUnitCount: 1))
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    .onDelete { offsets in
                        offsets.map { history.sessions[$0] }.forEach(history.delete)
                    }
                }
            }
        }
        .navigationTitle("Progress")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Clear History", systemImage: "trash") { confirmingClear = true }
                    .disabled(history.sessions.isEmpty)
                    .confirmationDialog("Clear all Zen history?", isPresented: $confirmingClear, titleVisibility: .visible) {
                        Button("Clear History", role: .destructive) { history.deleteAll() }
                    } message: {
                        Text("This can't be undone.")
                    }
            }
        }
    }
}

/// "Today, 12:47 PM", "Yesterday, 9:02 AM", or "Monday, 9:02 AM".
private func dayAndTime(_ date: Date) -> String {
    let time = date.formatted(date: .omitted, time: .shortened)
    let calendar = Calendar.current
    if calendar.isDateInToday(date) { return String(localized: "Today, \(time)") }
    if calendar.isDateInYesterday(date) { return String(localized: "Yesterday, \(time)") }
    return date.formatted(.dateTime.weekday(.wide).hour().minute())
}

private struct StatBlock: View {
    let value: String
    let label: LocalizedStringKey
    var spoken: String?

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .accessibilityLabel(spoken.map { Text($0) } ?? Text(value))
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .padding(.horizontal, 8)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack { ZenProgressScreen() }
        .environment(ZenRepository.preview())
}
