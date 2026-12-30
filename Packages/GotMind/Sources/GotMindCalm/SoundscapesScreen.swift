import SwiftUI
import GotMindModel

/// Mix ambient sounds, each with its own volume, and set a sleep timer.
struct SoundscapesScreen: View {
    @Environment(ZenAudio.self) private var audio

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Tap to play. Mix as many as you like; they keep playing when you lock your iPhone.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(Soundscape.allCases) { soundscape in
                        SoundscapeTile(soundscape: soundscape,
                                       playing: audio.playing.contains(soundscape),
                                       loading: audio.loading.contains(soundscape)) {
                            audio.toggle(soundscape)
                        }
                    }
                }

                if audio.isPlaying {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Mix").font(.headline)
                        ForEach(Soundscape.allCases.filter(audio.playing.contains)) { soundscape in
                            HStack {
                                Image(systemName: soundscape.systemImage)
                                    .frame(width: 24)
                                    .foregroundStyle(ZenPalette.accent)
                                Slider(value: Binding(
                                    get: { Double(audio.volumes[soundscape] ?? 0.7) },
                                    set: { audio.setVolume(Float($0), for: soundscape) }
                                ), in: 0...1) {
                                    Text("\(soundscape.title) volume")
                                }
                                .tint(ZenPalette.accent)
                            }
                        }
                    }
                    .padding()
                    .background(.fill.quaternary, in: .rect(cornerRadius: 18))
                    .transition(.opacity)
                }
            }
            .padding()
            .animation(.snappy, value: audio.playing)
        }
        .navigationTitle("Soundscapes")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                SleepTimerMenu()
            }
        }
    }
}

/// Off, or fade out after a while.
struct SleepTimerMenu: View {
    @Environment(ZenAudio.self) private var audio

    var body: some View {
        Menu {
            Picker("Sleep Timer", selection: Binding(
                get: { audio.sleepTimerEnd == nil ? 0 : -1 },
                set: { audio.setSleepTimer(minutes: $0 == 0 ? nil : $0) }
            )) {
                Text("Off").tag(0)
                ForEach([15, 30, 45, 60, 90], id: \.self) { Text("\($0) minutes").tag($0) }
            }
        } label: {
            // A plain HStack, because toolbars show only the icon of a Label.
            HStack(spacing: 4) {
                Image(systemName: audio.sleepTimerEnd == nil ? "moon.zzz" : "moon.zzz.fill")
                if let end = audio.sleepTimerEnd {
                    Text(timerInterval: Date.now...end, countsDown: true)
                        .monospacedDigit()
                }
            }
        }
        .disabled(!audio.isPlaying)
        .accessibilityLabel(Text("Sleep Timer"))
        .accessibilityValue(audio.sleepTimerEnd.map { Text("Stops at \($0, format: .dateTime.hour().minute())") } ?? Text("Off"))
    }
}

private struct SoundscapeTile: View {
    let soundscape: Soundscape
    let playing: Bool
    let loading: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: soundscape.systemImage)
                        .font(.title2)
                        .symbolEffect(.variableColor.iterative, isActive: playing)
                        .frame(height: 30)
                    Spacer()
                    if loading {
                        ProgressView()
                    } else {
                        Image(systemName: playing ? "pause.circle.fill" : "play.circle")
                            .font(.title2)
                    }
                }
                Text(soundscape.title)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(playing ? .white : .primary)
            .padding()
            .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
            .background(playing ? AnyShapeStyle(ZenPalette.button.gradient) : AnyShapeStyle(.fill.quaternary),
                        in: .rect(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(soundscape.title)
        .accessibilityValue(playing ? Text("Playing") : loading ? Text("Loading") : Text("Off"))
        .accessibilityAddTraits(playing ? .isSelected : [])
    }
}

/// A floating Liquid Glass bar on the Zen home while sounds play.
struct NowPlayingBar: View {
    @Environment(ZenAudio.self) private var audio
    let open: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: open) {
                HStack(spacing: 10) {
                    Image(systemName: "waveform")
                        .symbolEffect(.variableColor.iterative)
                        .foregroundStyle(ZenPalette.accent)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(Soundscape.allCases.filter(audio.playing.contains).map(\.title).formatted(.list(type: .and)))
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        if let end = audio.sleepTimerEnd {
                            Text("Stops in \(Text(timerInterval: Date.now...end, countsDown: true))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            Button("Stop", systemImage: "stop.fill") { audio.stopAll() }
                .labelStyle(.iconOnly)
                .buttonStyle(.glass)
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .glassEffect(.regular.interactive(), in: .capsule)
        .padding(.horizontal)
        .padding(.bottom, 8)
    }
}

#Preview {
    NavigationStack { SoundscapesScreen() }
        .environment(ZenAudio())
}
