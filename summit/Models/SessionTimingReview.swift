import Foundation

/// Presentation policy for an unfinished session reopened after a long gap.
enum SessionTimingReview {
    static let threshold: TimeInterval = 6 * 3600

    static func message(startedAt: Date, now: Date, isCompleted: Bool, hasLoggedSets: Bool) -> String? {
        let elapsed = now.timeIntervalSince(startedAt)
        guard !isCompleted, hasLoggedSets, elapsed.isFinite, elapsed > threshold else { return nil }
        let hours = Int(elapsed / 3600)
        let days = hours / 24
        let age = days > 0 ? "\(days) day\(days == 1 ? "" : "s") ago" : "\(hours) hours ago"
        return "This workout started \(age). Keep the original start time, or start timing from now? Your logged sets will be kept with either choice."
    }
}
