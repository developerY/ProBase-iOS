import Foundation

/// `UserDefaults` keys shared by GotMind feature modules.
public enum GotMindSettingsKeys {
    public static let soundEnabled = "gotmind.soundEnabled"
    public static let hapticsEnabled = "gotmind.hapticsEnabled"
    public static let memBloxDifficulty = "gotmind.memblox.difficulty"
    public static let mindWaveMode = "gotmind.mindwave.mode"

    // Zen
    public static let breathingTechnique = "gotmind.zen.breathing.technique"
    public static let breathingMinutes = "gotmind.zen.breathing.minutes"
    public static let breathingCustomInhale = "gotmind.zen.breathing.customInhale"
    public static let breathingCustomExhale = "gotmind.zen.breathing.customExhale"
    public static let breathingCues = "gotmind.zen.breathing.cues"
    public static let voiceGuidance = "gotmind.zen.voiceGuidance"
    public static let quietMinutes = "gotmind.zen.quiet.minutes"
    public static let quietStartBell = "gotmind.zen.quiet.startBell"
    public static let quietEndBell = "gotmind.zen.quiet.endBell"
    public static let quietSoundscape = "gotmind.zen.quiet.soundscape"
}
