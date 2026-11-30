import Foundation

public enum WAVFile {
    private static let headerSize = 44

    /// Encodes mono 32-bit IEEE float samples as a 44-byte-header WAV file.
    public static func encode(samples: [Float], sampleRate: Int) -> Data {
        let dataBytes = samples.count * 4
        var bytes: [UInt8] = []
        bytes.reserveCapacity(headerSize + dataBytes)
        appendText("RIFF", to: &bytes)
        appendUInt32(UInt32(36 + dataBytes), to: &bytes)
        appendText("WAVE", to: &bytes)
        appendText("fmt ", to: &bytes)
        appendUInt32(16, to: &bytes)
        appendUInt16(3, to: &bytes)                       // format code 3: IEEE float
        appendUInt16(1, to: &bytes)                       // 1 channel
        appendUInt32(UInt32(sampleRate), to: &bytes)
        appendUInt32(UInt32(sampleRate * 4), to: &bytes)  // byte rate
        appendUInt16(4, to: &bytes)                       // block align
        appendUInt16(32, to: &bytes)                      // bits per sample
        appendText("data", to: &bytes)
        appendUInt32(UInt32(dataBytes), to: &bytes)
        for sample in samples {
            appendUInt32(sample.bitPattern, to: &bytes)
        }
        return Data(bytes)
    }

    /// Decodes only the 44-byte-header layout that `encode` writes. Returns nil for any other data.
    public static func decode(_ data: Data) -> (samples: [Float], sampleRate: Int)? {
        let bytes = [UInt8](data)
        guard bytes.count >= headerSize else {
            return nil
        }
        guard matches(bytes, at: 0, "RIFF"),
              matches(bytes, at: 8, "WAVE"),
              matches(bytes, at: 12, "fmt "),
              matches(bytes, at: 36, "data") else {
            return nil
        }
        guard readUInt32(bytes, at: 4) == UInt32(bytes.count - 8),
              readUInt32(bytes, at: 16) == 16 else {
            return nil
        }
        guard readUInt16(bytes, at: 20) == 3,     // IEEE float
              readUInt16(bytes, at: 22) == 1,     // mono
              readUInt16(bytes, at: 32) == 4,     // block align
              readUInt16(bytes, at: 34) == 32 else { // bits per sample
            return nil
        }
        let sampleRate = readUInt32(bytes, at: 24)
        guard UInt64(readUInt32(bytes, at: 28)) == UInt64(sampleRate) * 4 else {
            return nil
        }
        let dataBytes = Int(readUInt32(bytes, at: 40))
        guard dataBytes == bytes.count - headerSize, dataBytes % 4 == 0 else {
            return nil
        }
        var samples: [Float] = []
        samples.reserveCapacity(dataBytes / 4)
        var offset = headerSize
        while offset < bytes.count {
            samples.append(Float(bitPattern: readUInt32(bytes, at: offset)))
            offset += 4
        }
        return (samples, Int(sampleRate))
    }

    private static func appendText(_ text: String, to bytes: inout [UInt8]) {
        bytes.append(contentsOf: Array(text.utf8))
    }

    private static func appendUInt16(_ value: UInt16, to bytes: inout [UInt8]) {
        bytes.append(UInt8(value & 0xFF))
        bytes.append(UInt8((value >> 8) & 0xFF))
    }

    private static func appendUInt32(_ value: UInt32, to bytes: inout [UInt8]) {
        bytes.append(UInt8(value & 0xFF))
        bytes.append(UInt8((value >> 8) & 0xFF))
        bytes.append(UInt8((value >> 16) & 0xFF))
        bytes.append(UInt8((value >> 24) & 0xFF))
    }

    private static func matches(_ bytes: [UInt8], at offset: Int, _ text: String) -> Bool {
        let expected = Array(text.utf8)
        guard offset + expected.count <= bytes.count else {
            return false
        }
        return Array(bytes[offset..<(offset + expected.count)]) == expected
    }

    private static func readUInt16(_ bytes: [UInt8], at offset: Int) -> UInt16 {
        return UInt16(bytes[offset]) | (UInt16(bytes[offset + 1]) << 8)
    }

    private static func readUInt32(_ bytes: [UInt8], at offset: Int) -> UInt32 {
        return UInt32(bytes[offset])
            | (UInt32(bytes[offset + 1]) << 8)
            | (UInt32(bytes[offset + 2]) << 16)
            | (UInt32(bytes[offset + 3]) << 24)
    }
}
