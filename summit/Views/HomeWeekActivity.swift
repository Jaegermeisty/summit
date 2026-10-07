import SwiftUI

/// A read-only view of completed sessions in the user's current calendar week.
/// No goal, schedule, streak, or new persisted state is inferred.
struct HomeWeekActivity: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let sessions: [WorkoutSession]
    var editGoal: () -> Void = {}
    @AppStorage("homeWeeklyGoal") private var weeklyGoal = 0

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { timeline in
            let calendar = SummitClock.calendar
            let now = SummitClock.now
            let week = calendar.dateInterval(of: .weekOfYear, for: now)
            let days = week.map { interval in
                (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: interval.start) }
            } ?? []
            let completed = sessions.filter { session in
                guard let week else { return false }
                return session.isCompleted && session.date >= week.start && session.date < week.end
            }

            VStack(alignment: .leading, spacing: 16) {
                let headerLayout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
                headerLayout {
                    Text("This Week")
                        .font(HomeTheme.font(18, weight: "DemiBold", relativeTo: .headline))
                        .foregroundStyle(HomeTheme.ink)
                    if !dynamicTypeSize.isAccessibilitySize { Spacer() }
                    Button(action: editGoal) {
                        Text(weeklyGoal > 0 ? "\(completed.count) / \(weeklyGoal) workouts" : "\(completed.count) workout\(completed.count == 1 ? "" : "s") · Set goal")
                            .font(HomeTheme.font(13, relativeTo: .caption))
                            .foregroundStyle(HomeTheme.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(weeklyGoal > 0 ? "\(completed.count) of \(weeklyGoal) weekly workouts. Edit goal" : "\(completed.count) workout\(completed.count == 1 ? "" : "s") this week. Set a goal")
                }
                HStack(spacing: 0) {
                    ForEach(days, id: \.self) { day in
                        let count = completed.filter { calendar.isDate($0.date, inSameDayAs: day) }.count
                        let isToday = calendar.isDate(day, inSameDayAs: now)
                        VStack(spacing: 8) {
                            ZStack {
                                Circle()
                                    .fill(count > 0 ? HomeTheme.orange : Color.clear)
                                    .overlay { Circle().strokeBorder(count > 0 ? HomeTheme.orange : HomeTheme.divider.opacity(0.65), lineWidth: 1.5) }
                                if count > 0 {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(HomeTheme.surface)
                                } else {
                                    Color.clear
                                }
                            }
                            .frame(width: 30, height: 30)
                            .overlay {
                                if isToday {
                                    Circle().strokeBorder(HomeTheme.orange.opacity(0.45), lineWidth: 1)
                                        .padding(-3)
                                }
                            }
                            Text(day, format: dynamicTypeSize.isAccessibilitySize ? .dateTime.weekday(.narrow) : .dateTime.weekday(.abbreviated))
                                .font(HomeTheme.font(11, weight: isToday ? "DemiBold" : "Regular", relativeTo: .caption2))
                                .foregroundStyle(isToday ? HomeTheme.link : HomeTheme.secondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(day, format: .dateTime.weekday(.wide).month().day()))
                        .accessibilityValue("\(count) completed session\(count == 1 ? "" : "s")\(isToday ? ", today" : "")")
                    }
                }

            }
            .padding(.top, 2)
            .padding(.bottom, 2)
        }
    }
}
