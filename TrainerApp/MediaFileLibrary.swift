import Foundation
import PracticeModel
import PracticeEngine
import PracticeSession

private struct FileMediaSource: MediaSource {
    let capabilities: Set<MediaCapability>
}

/// Resolves the sample clip to a local file. Every other ref resolves to nil.
struct MediaFileLibrary: MediaLibrary {
    let sampleClipURL: URL?

    func resolve(_ ref: MediaRef) -> (any MediaSource)? {
        guard url(for: ref) != nil else { return nil }
        return FileMediaSource(capabilities: Set(MediaCapability.allCases))
    }

    func url(for ref: MediaRef) -> URL? {
        guard ref.id == SampleIDs.sampleClip, let url = sampleClipURL,
              FileManager.default.fileExists(atPath: url.path) else { return nil }
        return url
    }
}
