import Foundation

public enum DurationParseError: Error, Equatable, CustomStringConvertible {
    case empty
    case invalid(String)
    case zero

    public var description: String {
        switch self {
        case .empty: "No duration given."
        case .invalid(let text): "Can't read \"\(text)\" as a duration. Try 45m, 2h, 1h30m or 1:30."
        case .zero: "Duration must be longer than zero."
        }
    }
}

public enum DurationParser {
    /// Parses "90" (minutes), "45s", "30m", "2h", "1d", "1h30m", "1h 30m", "1:30" (h:mm).
    public static func parse(_ raw: String) throws -> TimeInterval {
        let text = raw.trimmingCharacters(in: .whitespaces).lowercased()
        guard !text.isEmpty else { throw DurationParseError.empty }

        if let minutes = Double(text) {
            return try positive(minutes * 60, raw)
        }

        if text.contains(":") {
            let parts = text.split(separator: ":", omittingEmptySubsequences: false)
            guard parts.count == 2,
                  let hours = Int(parts[0]), let minutes = Int(parts[1]),
                  hours >= 0, (0..<60).contains(minutes), parts[1].count == 2
            else { throw DurationParseError.invalid(raw) }
            return try positive(TimeInterval(hours * 3600 + minutes * 60), raw)
        }

        let units: [Character: TimeInterval] = ["s": 1, "m": 60, "h": 3600, "d": 86400]
        var total: TimeInterval = 0
        var number = ""
        var sawUnit = false
        for char in text where char != " " {
            if char.isNumber || char == "." {
                number.append(char)
            } else if let unit = units[char], let value = Double(number) {
                total += value * unit
                number = ""
                sawUnit = true
            } else {
                throw DurationParseError.invalid(raw)
            }
        }
        guard number.isEmpty, sawUnit else { throw DurationParseError.invalid(raw) }
        return try positive(total, raw)
    }

    private static func positive(_ value: TimeInterval, _ raw: String) throws -> TimeInterval {
        guard value.isFinite else { throw DurationParseError.invalid(raw) }
        guard value > 0 else { throw DurationParseError.zero }
        return value
    }
}

public enum TimeOfDayParser {
    /// Parses "18:30", "6pm", "6:30pm", "6:30 am" into the next future occurrence after `now`.
    public static func nextOccurrence(of raw: String, after now: Date, calendar: Calendar = .current) -> Date? {
        var text = raw.trimmingCharacters(in: .whitespaces).lowercased().replacingOccurrences(of: " ", with: "")
        var meridiem: String?
        for suffix in ["am", "pm"] where text.hasSuffix(suffix) {
            meridiem = suffix
            text.removeLast(2)
        }
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
        guard (1...2).contains(parts.count), var hour = Int(parts[0]) else { return nil }
        var minute = 0
        if parts.count == 2 {
            guard parts[1].count == 2, let parsed = Int(parts[1]) else { return nil }
            minute = parsed
        }
        if let meridiem {
            guard (1...12).contains(hour) else { return nil }
            hour = hour % 12 + (meridiem == "pm" ? 12 : 0)
        } else if parts.count == 1 {
            return nil
        }
        guard (0..<24).contains(hour), (0..<60).contains(minute) else { return nil }

        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        components.second = 0
        return calendar.nextDate(after: now, matching: components, matchingPolicy: .nextTime)
    }
}

public enum RemainingFormatter {
    /// "2h 05m", "12m", "45s". Rounds up so a session never shows "0m" while still running.
    public static func string(for interval: TimeInterval) -> String {
        let seconds = max(0, Int(interval.rounded(.up)))
        if seconds < 60 { return "\(seconds)s" }
        let minutes = (seconds + 59) / 60
        if minutes < 60 { return "\(minutes)m" }
        let hours = minutes / 60
        let rest = minutes % 60
        if hours < 24 { return rest == 0 ? "\(hours)h" : String(format: "%dh %02dm", hours, rest) }
        let days = hours / 24
        let restHours = hours % 24
        return restHours == 0 ? "\(days)d" : "\(days)d \(restHours)h"
    }

    /// Short form for the menu bar: "2:05", "12m", "45s".
    public static func compact(for interval: TimeInterval) -> String {
        let seconds = max(0, Int(interval.rounded(.up)))
        if seconds < 60 { return "\(seconds)s" }
        let minutes = (seconds + 59) / 60
        if minutes < 60 { return "\(minutes)m" }
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
    }
}
