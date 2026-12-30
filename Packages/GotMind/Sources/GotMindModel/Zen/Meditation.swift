import Foundation

/// What a guided meditation is for.
public enum MeditationCategory: String, CaseIterable, Codable, Sendable, Identifiable {
    case calm, focus, mindfulness, gratitude, sleep

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .calm: String(localized: "Calm & Relaxation")
        case .focus: String(localized: "Focus & Clarity")
        case .mindfulness: String(localized: "Mindfulness")
        case .gratitude: String(localized: "Gratitude")
        case .sleep: String(localized: "Sleep Wind-Down")
        }
    }

    public var detail: String {
        switch self {
        case .calm: String(localized: "Slow the pace of the day and let tension go.")
        case .focus: String(localized: "Settle your attention before work or study.")
        case .mindfulness: String(localized: "Notice the present moment without judging it.")
        case .gratitude: String(localized: "Reflect on what you appreciate.")
        case .sleep: String(localized: "Unwind your body and mind for bed.")
        }
    }

    public var systemImage: String {
        switch self {
        case .calm: "leaf"
        case .focus: "scope"
        case .mindfulness: "eye"
        case .gratitude: "heart"
        case .sleep: "moon.stars"
        }
    }
}

/// A guided meditation: short prompts spread evenly through the session.
public struct Meditation: Identifiable, Sendable, Hashable {
    public let id: String
    public let category: MeditationCategory
    public let title: String
    public let summary: String
    public let minutes: Int
    public let steps: [String]

    public var duration: TimeInterval { Double(minutes) * 60 }

    /// The prompt to show at a moment in the session. Each prompt gets an equal share of the time.
    public func stepIndex(at elapsed: TimeInterval) -> Int {
        guard !steps.isEmpty, elapsed > 0 else { return 0 }
        let share = duration / Double(steps.count)
        return min(Int(elapsed / share), steps.count - 1)
    }

    /// When each prompt begins, in seconds from the start.
    public var stepStarts: [TimeInterval] {
        let share = duration / Double(max(steps.count, 1))
        return steps.indices.map { Double($0) * share }
    }
}

extension Meditation {
    /// The built-in sessions. Everything is bundled; nothing is downloaded.
    public static let library: [Meditation] = [
        Meditation(
            id: "calm-moment", category: .calm, title: String(localized: "A Moment of Calm"),
            summary: String(localized: "A gentle reset for the middle of a busy day."), minutes: 5,
            steps: [
                String(localized: "Sit comfortably and let your eyes close, or rest your gaze on the floor."),
                String(localized: "Take a slow breath in through your nose, and a long breath out."),
                String(localized: "Let your shoulders drop. Unclench your jaw. Soften your hands."),
                String(localized: "Notice the breath moving on its own. There's nothing to fix."),
                String(localized: "When a thought pulls you away, notice it, and come back to the breath."),
                String(localized: "Feel the weight of your body, supported by the chair or the floor."),
                String(localized: "Take one more full breath. When you're ready, open your eyes."),
            ]),
        Meditation(
            id: "calm-release", category: .calm, title: String(localized: "Release Tension"),
            summary: String(localized: "Find where you're holding stress, and let it soften."), minutes: 10,
            steps: [
                String(localized: "Settle in and take three slow breaths, each one a little longer on the way out."),
                String(localized: "Bring your attention to your forehead and eyes. Let them soften."),
                String(localized: "Move to your jaw and neck. Let them loosen a little."),
                String(localized: "Notice your shoulders. Breathe in, lift them slightly; breathe out, let them fall."),
                String(localized: "Feel your chest and belly rise and fall. Let the breath be easy."),
                String(localized: "Notice your hands and arms. Let them grow heavy."),
                String(localized: "Move down through your hips, legs and feet. Let them be still."),
                String(localized: "Rest in the whole body at once, breathing gently."),
                String(localized: "If tension returns somewhere, breathe into it, and let it go again."),
                String(localized: "Slowly bring movement back to your fingers and toes. Open your eyes when you're ready."),
            ]),
        Meditation(
            id: "focus-reset", category: .focus, title: String(localized: "Clear Mind"),
            summary: String(localized: "Three minutes to gather your attention."), minutes: 3,
            steps: [
                String(localized: "Sit upright and steady. Take one deep breath."),
                String(localized: "Pick one point of focus: the feeling of air at your nostrils."),
                String(localized: "Count each breath out, from one to five, then start again."),
                String(localized: "If you lose count, that's fine. Begin again at one."),
                String(localized: "Before you open your eyes, choose the one thing you'll do next."),
            ]),
        Meditation(
            id: "focus-intention", category: .focus, title: String(localized: "Set an Intention"),
            summary: String(localized: "Prepare for a demanding task with a clear purpose."), minutes: 8,
            steps: [
                String(localized: "Close your eyes and take a few slow breaths to arrive."),
                String(localized: "Think of the task ahead. Notice any feelings it brings up, without judging them."),
                String(localized: "Ask yourself what matters most about this task."),
                String(localized: "Put that into a few simple words, like 'careful and curious'."),
                String(localized: "Breathe in and silently say your words. Breathe out and let them settle."),
                String(localized: "Picture yourself starting the task calmly, one step at a time."),
                String(localized: "Notice your breath again, steady and ready."),
                String(localized: "Open your eyes, and carry your intention with you."),
            ]),
        Meditation(
            id: "mindful-breath", category: .mindfulness, title: String(localized: "Breath Awareness"),
            summary: String(localized: "The classic practice: rest your attention on breathing."), minutes: 10,
            steps: [
                String(localized: "Find a comfortable posture, upright but relaxed."),
                String(localized: "Notice where you feel the breath most clearly: nose, chest or belly."),
                String(localized: "Rest your attention there, and follow one breath all the way in and out."),
                String(localized: "The mind will wander. That's what minds do."),
                String(localized: "Each time you notice you've wandered, gently return. That noticing is the practice."),
                String(localized: "Let the breath be just as it is: long or short, deep or shallow."),
                String(localized: "Notice the small pause at the end of each breath out."),
                String(localized: "Widen your attention to the whole body breathing."),
                String(localized: "Take a moment to appreciate that you made time for this."),
            ]),
        Meditation(
            id: "mindful-sounds", category: .mindfulness, title: String(localized: "Open Awareness"),
            summary: String(localized: "Let sounds, sensations and thoughts come and go."), minutes: 12,
            steps: [
                String(localized: "Settle in, and take a few slow breaths."),
                String(localized: "Turn your attention to sounds: near, far, loud, quiet."),
                String(localized: "Let them come to you. No need to name them."),
                String(localized: "Now notice sensations in the body: warmth, pressure, tingling."),
                String(localized: "Notice thoughts as they appear, like clouds passing across the sky."),
                String(localized: "You don't need to follow them or push them away."),
                String(localized: "Rest as the space in which everything comes and goes."),
                String(localized: "If you feel lost, come back to one breath, then open up again."),
                String(localized: "Slowly let your attention return to the room around you."),
            ]),
        Meditation(
            id: "gratitude-three", category: .gratitude, title: String(localized: "Three Good Things"),
            summary: String(localized: "Notice what went well, however small."), minutes: 5,
            steps: [
                String(localized: "Close your eyes and take a slow breath."),
                String(localized: "Bring to mind one thing that went well today, however small."),
                String(localized: "Stay with it. Notice how it feels to remember it."),
                String(localized: "Now think of a second thing, perhaps something someone did for you."),
                String(localized: "And a third: something about this moment you can appreciate."),
                String(localized: "Breathe in that warmth. Breathe out and let it spread."),
            ]),
        Meditation(
            id: "gratitude-kindness", category: .gratitude, title: String(localized: "Kindness"),
            summary: String(localized: "Send good wishes to yourself and others."), minutes: 8,
            steps: [
                String(localized: "Sit comfortably and rest a hand on your heart if you like."),
                String(localized: "Silently wish yourself well: 'May I be safe. May I be at ease.'"),
                String(localized: "Picture someone you care about. Wish them the same."),
                String(localized: "Picture someone you barely know, like a neighbor or a shop assistant. Wish them well too."),
                String(localized: "If it feels right, include someone you find difficult."),
                String(localized: "Let your good wishes widen to everyone, everywhere."),
                String(localized: "Come back to yourself: 'May I be kind to myself today.'"),
            ]),
        Meditation(
            id: "sleep-body", category: .sleep, title: String(localized: "Body Scan for Sleep"),
            summary: String(localized: "Relax from head to toe as you settle into bed."), minutes: 15,
            steps: [
                String(localized: "Lie down and get comfortable. Let the bed hold your full weight."),
                String(localized: "Take a slow breath in, and a long, easy breath out."),
                String(localized: "Let your face relax: forehead, eyes, cheeks, jaw."),
                String(localized: "Let your neck and shoulders sink into the pillow."),
                String(localized: "Feel your arms grow heavy, from shoulders to fingertips."),
                String(localized: "Let your chest and belly rise and fall slowly."),
                String(localized: "Let your lower back and hips melt into the bed."),
                String(localized: "Feel your legs become heavy and warm."),
                String(localized: "Let your feet and toes relax completely."),
                String(localized: "Your whole body is heavy, warm and still."),
                String(localized: "There's nothing left to do today. Let yourself drift."),
            ]),
        Meditation(
            id: "sleep-counting", category: .sleep, title: String(localized: "Counting Down"),
            summary: String(localized: "A slow countdown to quiet a busy mind."), minutes: 10,
            steps: [
                String(localized: "Lie comfortably and close your eyes."),
                String(localized: "With each breath out, count down slowly from ten."),
                String(localized: "Let each number feel a little heavier and slower than the last."),
                String(localized: "If you lose your place, start again from ten. There's no hurry."),
                String(localized: "Picture each number fading as you breathe out."),
                String(localized: "When you reach one, simply rest in the quiet."),
                String(localized: "Let your breathing slow on its own, as you drift toward sleep."),
            ]),
    ]

    public static func sessions(in category: MeditationCategory) -> [Meditation] {
        library.filter { $0.category == category }
    }

    /// Today's suggestion: rotates through the library by day, preferring sleep sessions in the evening.
    public static func suggestion(for date: Date, calendar: Calendar = .current) -> Meditation {
        let hour = calendar.component(.hour, from: date)
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        let pool = hour >= 20 || hour < 4 ? sessions(in: .sleep) : library.filter { $0.category != .sleep }
        return pool[day % pool.count]
    }
}
