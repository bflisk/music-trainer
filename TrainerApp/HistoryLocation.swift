import Foundation

/// Where the history file and the media files live.
enum HistoryLocation {
    /// Application Support/history.json. Makes the folder.
    static func historyURL() throws -> URL {
        try supportFolder().appendingPathComponent("history.json")
    }

    /// Application Support/Media. Makes the folder.
    static func mediaFolder() throws -> URL {
        let folder = try supportFolder().appendingPathComponent("Media", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// Renames the file to history-damaged-<yyyyMMdd-HHmmss>.json in the same folder. Never deletes it.
    static func setAside(_ url: URL, now: Date) throws -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let name = "history-damaged-" + formatter.string(from: now) + ".json"
        let target = url.deletingLastPathComponent().appendingPathComponent(name)
        try FileManager.default.moveItem(at: url, to: target)
        return target
    }

    private static func supportFolder() throws -> URL {
        let folder = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                 appropriateFor: nil, create: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }
}
