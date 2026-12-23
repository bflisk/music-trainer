import AVFoundation
import Foundation
import MusicCore
import PracticeSession

/// The built-in practice clip: Am, F, C, G at 120 bpm, one bar each.
enum SampleClip {
    static let fileName = "sample-clip.caf"
    static let sampleRate: Double = 48000
    static let tempo: Double = 120
    static let beatsPerBar = 4
    static let arpeggioToneSeconds: Double = 1.0
    static let bassToneSeconds: Double = 2.0
    static let bassOctaveShift = 12
    /// Root pitch class and chord quality id, one bar each.
    static let progression: [(root: Int, quality: String)] = [(9, "min"), (5, "maj"), (0, "maj"), (7, "maj")]

    /// Writes the clip if the file does not exist. Returns its URL.
    static func ensure(in directory: URL) throws -> URL {
        let url = directory.appendingPathComponent(fileName)
        if FileManager.default.fileExists(atPath: url.path) { return url }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let beat = 60 / tempo
        var tones: [Tone] = []
        for (bar, entry) in progression.enumerated() {
            guard let row = BuiltInCatalogs.chordQualities.row(id: entry.quality) else { continue }
            let pitches = PromptSounds.voicing(Chord(root: entry.root, quality: row, inversion: 0))
            let barStart = Double(bar) * Double(beatsPerBar) * beat
            for step in 0..<beatsPerBar {
                tones.append(Tone(pitch: pitches[step % pitches.count],
                                  offsetSeconds: barStart + Double(step) * beat, seconds: arpeggioToneSeconds))
            }
            tones.append(Tone(pitch: Pitch(midi: pitches[0].midi - bassOctaveShift),
                              offsetSeconds: barStart, seconds: bassToneSeconds))
        }
        var samples = PluckSynth.render(tones, sampleRate: sampleRate)
        let total = Int(SampleRoutines.clipSeconds * sampleRate)
        if samples.count > total { samples.removeLast(samples.count - total) }
        if samples.count < total { samples += [Float](repeating: 0, count: total - samples.count) }

        guard let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate,
                                         channels: 1, interleaved: false),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count))
        else { throw CocoaError(.fileWriteUnknown) }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { source in
            buffer.floatChannelData![0].update(from: source.baseAddress!, count: samples.count)
        }
        // Write beside the target, then move into place, so a half-written file never counts as existing.
        let temporary = directory.appendingPathComponent("sample-clip-\(UUID().uuidString).tmp.caf")
        do {
            do {
                let file = try AVAudioFile(forWriting: temporary, settings: format.settings,
                                           commonFormat: .pcmFormatFloat32, interleaved: false)
                try file.write(from: buffer)
            }   // the file closes here
            try FileManager.default.moveItem(at: temporary, to: url)
        } catch {
            try? FileManager.default.removeItem(at: temporary)
            throw error
        }
        return url
    }
}
