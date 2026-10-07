import Foundation

enum SessionDuration {
    static func seconds(start: Date, end: Date?, override: Double?, now: Date = .now) -> Double? {
        if let override, override.isFinite, override > 0 { return override }
        return HomeProgressSnapshot.elapsed(start: start, end: end, now: now)
    }

    static func editedSeconds(hours: String, minutes: String) -> Double? {
        guard let hours = Int(hours), let minutes = Int(minutes),
              (0...999).contains(hours), (0...59).contains(minutes),
              hours > 0 || minutes > 0 else { return nil }
        return Double(hours * 3600 + minutes * 60)
    }

    static func label(_ seconds: Double?) -> String {
        guard let seconds, seconds.isFinite, seconds > 0 else { return "Not recorded" }
        if seconds < 60 { return "Less than 1 minute" }
        let minutes = Int(seconds / 60)
        return minutes >= 60 ? "\(minutes / 60) hr \(minutes % 60) min" : "\(minutes) min"
    }
}
