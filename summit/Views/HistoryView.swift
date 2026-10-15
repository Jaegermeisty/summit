import SwiftUI
import SwiftData
import UIKit
import StoreKit

struct HistoryView: View {
    var showsCloseButton = true
    var openWorkouts: (() -> Void)? = nil
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @EnvironmentObject private var purchaseManager: PurchaseManager
    @State private var purchaseNotice: PurchaseNotice?
    @State private var displayLimit = 5
    @Query(filter: #Predicate<WorkoutSession> { $0.isCompleted == true },
           sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]

    private var visibleSessions: [WorkoutSession] {
        Array(sessions.prefix(purchaseManager.isPro ? displayLimit : 3))
    }

    private var months: [Date] {
        Array(Set(visibleSessions.map { month(for: $0.date) })).sorted(by: >)
    }

    private func month(for date: Date) -> Date {
        Calendar.current.dateInterval(of: .month, for: date)?.start ?? date
    }

    var body: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width >= 760 && !dynamicTypeSize.isAccessibilitySize
            ScrollView {
                Group {
                    if wide {
                    VStack(alignment: .leading, spacing: 22) {
                        historyHeader
                        if sessions.isEmpty {
                            historyFeed
                        } else {
                            historyGrid
                        }
                        if !purchaseManager.isPro && sessions.count > 3 { historyUpsell }
                    }
                    .padding(.horizontal, 28)
                    .frame(maxWidth: 1200)
                    .frame(maxWidth: .infinity)
                    } else {
                    VStack(alignment: .leading, spacing: 28) {
                        historyHeader
                        historyFeed
                        if !purchaseManager.isPro && !sessions.isEmpty { historyUpsell }
                    }
                    .frame(maxWidth: 680)
                    .padding(.horizontal, 22)
                    .frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, wide ? 28 : 14)
                .padding(.bottom, 48)
            }
        }
        .background(HomeCanvas())
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(HomeTheme.canvas, for: .navigationBar)
        .toolbarColorScheme(.light, for: .navigationBar)
        .environment(\.colorScheme, .light)
        .purchaseFeedback($purchaseNotice)
        .tint(HomeTheme.link)
        .toolbar {
            if showsCloseButton {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
        .onAppear {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        }
    }

    private var historyHeader: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 8) {
                Text("History").font(HomeTheme.font(34, weight: "Bold", relativeTo: .largeTitle))
                    .foregroundStyle(HomeTheme.ink)
                Text(purchaseManager.isPro ? "\(sessions.count) completed workout\(sessions.count == 1 ? "" : "s")" : (sessions.isEmpty ? "Your completed workouts" : "Your latest \(min(sessions.count, 3)) completed workout\(min(sessions.count, 3) == 1 ? "" : "s")"))
                    .font(HomeTheme.font(15)).foregroundStyle(HomeTheme.secondary)
            }
            Spacer()
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(HomeTheme.link)
                .frame(width: 60, height: 60)
                .background(HomeTheme.peach, in: Circle())
                .accessibilityHidden(true)
        }
    }

    private var historyGrid: some View {
        VStack(spacing: 18) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 18), GridItem(.flexible(), spacing: 18)], spacing: 18) {
                ForEach(visibleSessions) { session in
                    NavigationLink {
                        HistorySessionDetailView(session: session)
                    } label: {
                        HistoryGridCard(session: session)
                    }
                    .buttonStyle(.plain)
                }
            }
            if purchaseManager.isPro && displayLimit < sessions.count {
                Button("Show more workouts") { displayLimit += 5 }
                    .font(HomeTheme.font(15, weight: "DemiBold"))
                    .foregroundStyle(HomeTheme.link)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .homeRaisedSurface()
            }
        }
    }

    @ViewBuilder
    private var historyFeed: some View {
        if sessions.isEmpty {
            VStack(alignment: .leading, spacing: 18) {
                VStack(spacing: 9) {
                    Image(systemName: "calendar")
                        .font(.system(size: 32, weight: .light))
                        .foregroundStyle(HomeTheme.secondary)
                        .accessibilityHidden(true)
                    Text("No workouts yet")
                        .font(HomeTheme.font(20, weight: "DemiBold", relativeTo: .title3))
                        .foregroundStyle(HomeTheme.ink)
                    Text("Your completed workouts will appear here.")
                        .font(HomeTheme.font(14, relativeTo: .subheadline))
                        .foregroundStyle(HomeTheme.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                if let openWorkouts {
                    Button("Go to Workouts", action: openWorkouts)
                        .buttonStyle(HomePrimaryButtonStyle())
                } else if showsCloseButton {
                    Button("Back to training") { dismiss() }
                        .buttonStyle(HomePrimaryButtonStyle())
                }
            }
            .padding(20)
            .homeRaisedSurface()
        } else {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(months, id: \.self) { month in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(month, format: .dateTime.month(.wide).year())
                            .font(HomeTheme.font(13, weight: "DemiBold"))
                            .foregroundStyle(HomeTheme.link)
                            .padding(.bottom, 8)
                        ForEach(visibleSessions.filter { self.month(for: $0.date) == month }) { session in
                            NavigationLink {
                                HistorySessionDetailView(session: session)
                            } label: {
                                HistoryRowView(session: session)
                            }
                            .buttonStyle(.plain)
                            Rectangle().fill(HomeTheme.divider.opacity(0.65)).frame(height: 0.5)
                        }
                    }
                }
                if purchaseManager.isPro && displayLimit < sessions.count {
                    Button("Show more workouts") { displayLimit += 5 }
                        .font(HomeTheme.font(15, weight: "DemiBold"))
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(HomeTheme.surface, in: Capsule())
                }
            }
        }
    }

    private var historyUpsell: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Full history with Pro", systemImage: "lock.open")
                .font(HomeTheme.font(19, weight: "DemiBold"))
                .foregroundStyle(HomeTheme.ink)
            Text("Revisit every workout and explore your analytics.")
                .font(HomeTheme.font(14)).foregroundStyle(HomeTheme.secondary)
            Button { Task { purchaseNotice = await purchaseManager.purchase() } } label: {
                Text("Unlock Pro").frame(maxWidth: .infinity)
            }
            .buttonStyle(HomePrimaryButtonStyle())
            .disabled(purchaseManager.isProcessing)
            HStack {
                Text(purchaseManager.product.map { "\($0.displayPrice) · One-time purchase" } ?? "One-time purchase")
                Spacer()
                Button("Restore") { Task { purchaseNotice = await purchaseManager.restorePurchases() } }
                    .frame(minHeight: 44)
                    .disabled(purchaseManager.isProcessing)
            }
            .font(HomeTheme.font(12, relativeTo: .caption))
            .foregroundStyle(HomeTheme.secondary)
        }
        .padding(20).homeRaisedSurface()
    }
}

private struct HistoryGridCard: View {
    let session: WorkoutSession

    private var setCount: Int {
        session.exerciseLogs.reduce(0) { $0 + $1.recordedSetCount }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 2) {
                    Text(session.date, format: .dateTime.weekday(.abbreviated))
                        .font(HomeTheme.font(12))
                    Text(session.date, format: .dateTime.day())
                        .font(HomeTheme.font(22, weight: "DemiBold"))
                }
                .foregroundStyle(HomeTheme.ink)
                .frame(width: 58, height: 58)
                .background(HomeTheme.canvas, in: RoundedRectangle(cornerRadius: 14))

                VStack(alignment: .leading, spacing: 5) {
                    Text(session.workoutTemplateName)
                        .font(HomeTheme.font(20, weight: "DemiBold", relativeTo: .title3))
                        .foregroundStyle(HomeTheme.ink)
                        .lineLimit(2)
                    let context = [session.workoutPlanName, session.phaseName ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
                    if !context.isEmpty {
                        Text(context)
                            .font(HomeTheme.font(13))
                            .foregroundStyle(HomeTheme.secondary)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(HomeTheme.secondary)
                    .accessibilityHidden(true)
            }
            Spacer(minLength: 0)
            HStack(spacing: 16) {
                Label("\(setCount) set\(setCount == 1 ? "" : "s")", systemImage: "checkmark.circle")
                if let duration = SessionDuration.seconds(start: session.timingStart, end: session.completedAt, override: session.durationOverrideSeconds) {
                    Label(SessionDuration.label(duration), systemImage: "clock")
                }
                Spacer(minLength: 0)
                Text(session.date, format: .dateTime.hour().minute())
                    .foregroundStyle(HomeTheme.secondary)
            }
            .font(HomeTheme.font(12, weight: "Medium", relativeTo: .caption))
            .foregroundStyle(SessionStyle.evergreen)
        }
        .frame(maxWidth: .infinity, minHeight: 142, alignment: .topLeading)
        .padding(18)
        .homeRaisedSurface()
        .contentShape(RoundedRectangle(cornerRadius: 22))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Open workout details")
    }
}

struct HistoryRowView: View {
    let session: WorkoutSession
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 18))
        return layout {
            VStack(spacing: 3) {
                Text(session.date, format: .dateTime.day())
                    .font(HomeTheme.font(27, weight: "Medium", relativeTo: .title2))
                    .foregroundStyle(HomeTheme.ink)
                Text(session.date, format: .dateTime.weekday(.abbreviated))
                    .font(HomeTheme.font(12, relativeTo: .caption)).foregroundStyle(HomeTheme.secondary)
            }
            .frame(minWidth: 42)
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline) {
                    Text(session.workoutTemplateName)
                        .font(HomeTheme.font(20, weight: "DemiBold", relativeTo: .title3))
                        .foregroundStyle(HomeTheme.ink)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(HomeTheme.secondary).accessibilityHidden(true)
                }
                let context = [session.workoutPlanName, session.phaseName ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
                if !context.isEmpty {
                    Text(context).font(HomeTheme.font(13)).foregroundStyle(HomeTheme.secondary)
                }
                Text(session.date, format: .dateTime.hour().minute())
                    .font(HomeTheme.font(12, relativeTo: .caption)).foregroundStyle(HomeTheme.secondary)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 14) { metrics }
                    VStack(alignment: .leading, spacing: 6) { metrics }
                }
                .font(HomeTheme.font(12, weight: "Medium", relativeTo: .caption))
                .foregroundStyle(SessionStyle.evergreen)
            }
        }
        .padding(.vertical, 16)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Open workout details")
    }

    @ViewBuilder private var metrics: some View {
        let count = session.exerciseLogs.reduce(0) { $0 + $1.recordedSetCount }
        if count > 0 { Label("\(count) set\(count == 1 ? "" : "s")", systemImage: "checkmark.circle") }
        if let duration = SessionDuration.seconds(start: session.timingStart, end: session.completedAt, override: session.durationOverrideSeconds) {
            Label(SessionDuration.label(duration), systemImage: "clock")
        }
    }
}

/// A completed-session summary. Editing uses the existing logger and duration editor.
struct HistorySessionDetailView: View {
    let session: WorkoutSession
    @Environment(\.modelContext) private var modelContext
    @AppStorage(WeightUnit.storageKey) private var weightUnitRaw = WeightUnit.kg.rawValue
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var logs: [ExerciseLog] = []
    @State private var showingDuration = false
    private var unit: WeightUnit { WeightUnit(rawValue: weightUnitRaw) ?? .kg }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(session.date, format: .dateTime.weekday(.wide).day().month(.wide).year())
                        .font(HomeTheme.font(13)).foregroundStyle(HomeTheme.link)
                    Text(session.workoutTemplateName)
                        .font(HomeTheme.font(32, weight: "Bold", relativeTo: .largeTitle))
                        .foregroundStyle(HomeTheme.ink)
                    if !session.workoutPlanName.isEmpty {
                        Text(session.workoutPlanName).foregroundStyle(HomeTheme.secondary)
                    }
                    if let phase = session.phaseName, !phase.isEmpty {
                        Text(phase).font(HomeTheme.font(14)).foregroundStyle(HomeTheme.secondary)
                    }
                }
                let summaryLayout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 18))
                    : AnyLayout(HStackLayout(alignment: .top, spacing: 16))
                summaryLayout {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(logs.reduce(0) { $0 + $1.recordedSetCount })")
                            .font(HomeTheme.font(26, weight: "DemiBold", relativeTo: .title2))
                        Text("Recorded sets").font(HomeTheme.font(12))
                    }
                    if !dynamicTypeSize.isAccessibilitySize { Spacer() }
                    Button { showingDuration = true } label: {
                        VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing, spacing: 6) {
                            Text(SessionDuration.label(SessionDuration.seconds(start: session.timingStart, end: session.completedAt, override: session.durationOverrideSeconds)))
                                .font(HomeTheme.font(20, weight: "DemiBold", relativeTo: .title3))
                            Label("Edit duration", systemImage: "pencil").font(HomeTheme.font(12))
                        }
                    }
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(SessionStyle.evergreen)
                .padding(20).background(SessionStyle.recordedTint, in: RoundedRectangle(cornerRadius: 18))
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("Exercises").font(HomeTheme.font(19, weight: "DemiBold"))
                        Spacer()
                        Text("\(logs.count)").foregroundStyle(HomeTheme.secondary)
                    }.padding(.bottom, 8)
                    ForEach(logs) { log in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(log.exerciseName).font(HomeTheme.font(18, weight: "DemiBold"))
                            if log.isRetained {
                                Text("Earlier in this session").font(HomeTheme.font(13, weight: "DemiBold")).foregroundStyle(HomeTheme.secondary)
                            }
                            Text(log.setsSummary)
                                .font(HomeTheme.font(14)).foregroundStyle(HomeTheme.secondary)
                            Text(log.weightBasis.label(totalKg: log.weight, unit: unit) + (log.usesBodyweight ? " external" : ""))
                                .font(HomeTheme.font(14, weight: "Medium")).foregroundStyle(HomeTheme.link)
                            if log.usesBodyweight {
                                Text("Bodyweight: \(unit.format(log.bodyweightKg)) \(unit.symbol)")
                                    .font(HomeTheme.font(13)).foregroundStyle(HomeTheme.secondary)
                            }
                            if let notes = log.notes, !notes.isEmpty {
                                Text(notes).font(HomeTheme.font(13)).foregroundStyle(HomeTheme.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 18)
                        Rectangle().fill(HomeTheme.divider).frame(height: 0.5)
                    }
                    if logs.isEmpty { Text("No exercise records for this session.").padding(.vertical, 18) }
                }
                .foregroundStyle(HomeTheme.ink)
                NavigationLink {
                    WorkoutSessionView(session: session, workout: DataHelpers.workout(with: session.workoutTemplateId, in: modelContext) ?? Workout(name: session.workoutTemplateName))
                } label: {
                    Label("Edit workout", systemImage: "slider.horizontal.3")
                        .font(HomeTheme.font(16, weight: "DemiBold"))
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(HomeTheme.surface, in: RoundedRectangle(cornerRadius: 16))
                }
            }
            .frame(maxWidth: 680).padding(22).frame(maxWidth: .infinity)
        }
        .background(HomeCanvas())
        .navigationBarTitleDisplayMode(.inline)
        .tint(HomeTheme.link)
        .environment(\.colorScheme, .light)
        .onAppear { logs = DataHelpers.logs(for: session, in: modelContext) }
        .sheet(isPresented: $showingDuration) {
            SessionDurationView(session: session, endingAt: session.completedAt ?? .now) { _ in showingDuration = false }
        }
    }
}

struct HistoryUpsellCard: View {
    let title: String
    let subtitle: String
    let features: [String]
    let priceText: String?
    let billingText: String?
    let primaryTitle: String
    let primaryAction: () -> Void
    let restoreAction: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(Color.summitOrange.opacity(0.15))
                        .frame(width: 52, height: 52)
                    Image(systemName: "sparkles")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Color.summitOrange)
                }

                Text(title)
                    .font(.custom("Avenir Next", size: 20))
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.summitText)

                Text(subtitle)
                    .font(.custom("Avenir Next", size: 13))
                    .foregroundStyle(Color.summitTextSecondary)
                    .multilineTextAlignment(.center)
            }

            VStack(alignment: .leading, spacing: 10) {
                ForEach(features, id: \.self) { item in
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Color.summitOrange)
                        Text(item)
                            .font(.custom("Avenir Next", size: 13))
                            .foregroundStyle(Color.summitText)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.summitCardElevated)
            )

            if let priceText {
                VStack(spacing: 4) {
                    Text(priceText)
                        .font(.custom("Avenir Next", size: 13))
                        .foregroundStyle(Color.summitTextSecondary)
                    if let billingText {
                        Text(billingText)
                            .font(.custom("Avenir Next", size: 12))
                            .foregroundStyle(Color.summitTextTertiary)
                    }
                }
            }

            Button {
                primaryAction()
            } label: {
                Text(primaryTitle)
                    .font(.custom("Avenir Next", size: 15))
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.summitBackground)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.summitOrange)
                    )
            }
            .buttonStyle(.plain)

            Button("Restore Purchase") {
                restoreAction()
            }
            .font(.custom("Avenir Next", size: 12))
            .foregroundStyle(Color.summitTextTertiary)
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.summitCard)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.summitOrange.opacity(0.12), lineWidth: 1)
                )
        )
    }
}
