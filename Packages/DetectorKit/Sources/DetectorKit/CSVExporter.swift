import Foundation

public enum CSVExporter {
    private static let columnLine = "entry_id,mode,kind,name,raw_notes,cents,onset_s,fast_note,fast_algorithm_ms,fast_total_ms,fast_corrections,slow_notes,slow_algorithm_ms,slow_total_ms,slow_corrections,hold_ms,corrected,test_number,item_index,expected,name_correct,notes_correct,redo_count,superseded"

    /// Returns the export text. Header lines start with "# ". Rows are oldest first.
    public static func export(entries: [HistoryEntry], session: SessionInfo,
                              calibration: Calibration, speedRuns: [SpeedRunResult],
                              sampleRate: Double) -> String {
        var lines: [String] = []
        lines.append("# sample_rate=" + fixed(sampleRate))
        lines.append("# buffer_frames=\(session.bufferFrames)")
        lines.append("# input_delay_ms=" + fixed(session.inputDelayMs))
        lines.append("# input_name=" + quoted(session.inputName))
        lines.append("# tuning_offset_cents=" + fixed(calibration.tuningOffsetCents))
        lines.append("# noise_floor_db=" + fixed(calibration.noiseFloorDb))
        lines.append("# string_levels_db=" + calibration.stringLevelsDb.map { fixed($0) }.joined(separator: ";"))
        for run in speedRuns {
            lines.append("# speed_run item=\(run.itemIndex) bpm=\(run.bpm) expected=\(run.expectedCount) matched=\(run.matched) extra=\(run.extra) missing=\(run.missing)")
        }
        lines.append(columnLine)
        for entry in entries.reversed() {
            lines.append(row(for: entry, sampleRate: sampleRate).joined(separator: ","))
        }
        return lines.map { $0 + "\n" }.joined()
    }

    private static func row(for entry: HistoryEntry, sampleRate: Double) -> [String] {
        let event = entry.event
        let displayed = event.displayed
        let fast = event.fast
        let slow = event.slow
        var fields: [String] = [
            String(entry.id),
            entry.mode.rawValue,
            displayed.map { $0.kind.rawValue } ?? "",
            quoted(displayed?.name ?? ""),
            quoted(displayed?.rawLine ?? ""),
            optionalFixed(displayed?.centsOffset),
            fixed(Double(event.onsetSample) / sampleRate),
            quoted(fast?.detection.rawLine ?? ""),
            optionalFixed(fast?.algorithmTimeMs),
            optionalFixed(entry.fastTotalTimeMs),
            fast.map { String($0.correctionCount) } ?? "",
            quoted(slow?.detection.rawLine ?? ""),
            optionalFixed(slow?.algorithmTimeMs),
            optionalFixed(entry.slowTotalTimeMs),
            slow.map { String($0.correctionCount) } ?? "",
            optionalFixed(event.holdTimeMs),
            boolText(event.corrected),
        ]
        if let test = entry.test {
            fields.append(String(test.testNumber))
            fields.append(String(test.itemIndex))
            fields.append(quoted(test.expected))
            fields.append(boolText(test.nameCorrect))
            fields.append(test.notesCorrect.map { boolText($0) } ?? "")
            fields.append(String(test.redoCount))
            fields.append(boolText(test.superseded))
        } else {
            fields.append(contentsOf: Array(repeating: "", count: 7))
        }
        return fields
    }

    private static func fixed(_ value: Double) -> String {
        return String(format: "%.2f", value)
    }

    private static func optionalFixed(_ value: Double?) -> String {
        return value.map { fixed($0) } ?? ""
    }

    private static func boolText(_ value: Bool) -> String {
        return value ? "true" : "false"
    }

    /// Wraps the text in quotes when it has a comma or a quote. Doubles each quote inside.
    private static func quoted(_ text: String) -> String {
        guard text.contains(",") || text.contains("\"") else {
            return text
        }
        return "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
