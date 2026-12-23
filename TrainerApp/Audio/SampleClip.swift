import AVFoundation
import Foundation
import MusicCore
import PracticeSession

/// The built-in practice clip: Am, F, C, G at 120 bpm, one bar each.
enum SampleClip {
    static let fileName = "sample-clip.caf"
    static let sampleRate: Double = 48000

    /// Writes the clip if the file does not exist. Returns its URL.
    static func ensure(in directory: URL) throws -> URL {
        let url = directory.appendingPathComponent(fileName)
        if FileManager.default.fileExists(atPath: url.path) { return url }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let beat = 0.5
        let chords: [(Int, String)] = [(9, "min"), (5, "maj"), (0, "maj"), (7, "maj")]
        var tones: [Tone] = []
        for (bar, entry) in chords.enumerated() {
            guard let row = BuiltInCatalogs.chordQualities.row(id: entry.1) else { continue }
            let pitches = PromptSounds.voicing(Chord(root: entry.0, quality: row, inversion: 0))
            let barStart = Double(bar) * 4 * beat
            for step in 0..<4 {
                tones.append(Tone(pitch: pitches[step % pitches.count],
                                  offsetSeconds: barStart + Double(step) * beat, seconds: 1.0))
            }
            tones.append(Tone(pitch: Pitch(midi: pitches[0].midi - 12),
                              offsetSeconds: barStart, seconds: 2.0))
        }
        var samples = PluckSynth.render(tones, sampleRate: sampleRate)
        let total = Int(SampleRoutines.clipSeconds * sampleRate)
        if samples.count < total { samples += [Float](repeating: 0, count: total - samples.count) }

        guard let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate,
                                         channels: 1, interleaved: false),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count))
        else { throw CocoaError(.fileWriteUnknown) }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { source in
            buffer.floatChannelData![0].update(from: source.baseAddress!, count: samples.count)
        }
        let file = try AVAudioFile(forWriting: url, settings: format.settings,
                                   commonFormat: .pcmFormatFloat32, interleaved: false)
        try file.write(from: buffer)
        return url
    }
}
