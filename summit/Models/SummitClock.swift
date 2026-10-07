import Foundation

enum SummitClock {
    static var now: Date {
        #if SUMMIT_SCREENSHOTS
        Date(timeIntervalSince1970: 1_790_926_860) // 2026-10-02 09:41 Europe/Oslo
        #else
        Date()
        #endif
    }
    static var calendar: Calendar {
        #if SUMMIT_SCREENSHOTS
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "Europe/Oslo")!
        value.firstWeekday = 2
        return value
        #else
        Calendar.current
        #endif
    }
}
