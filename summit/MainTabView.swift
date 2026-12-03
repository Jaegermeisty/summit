import SwiftUI
import SwiftData
import UIKit

struct MainTabView: View {
    @AppStorage("homeDisplayName") private var displayName = ""
    @State private var selectedTab: Tab = .home
    @State private var sessionInputFocused = false

    enum Tab: CaseIterable {
        case home, workouts, analytics, history

        var title: String {
            switch self {
            case .home: "Home"
            case .workouts: "Workouts"
            case .analytics: "Analytics"
            case .history: "History"
            }
        }

        var symbol: String {
            switch self {
            case .home: "house.fill"
            case .workouts: "dumbbell.fill"
            case .analytics: "chart.bar.fill"
            case .history: "clock.arrow.circlepath"
            }
        }
    }

    var body: some View {
        Group {
            if HomeDisplayNamePolicy.normalized(displayName).isEmpty {
                NameWelcomeView()
            } else {
                mainTabs
            }
        }
    }

    private var mainTabs: some View {
        VStack(spacing: 0) {
            Group {
                if UIDevice.current.userInterfaceIdiom == .pad {
                    ZStack {
                        ForEach(Tab.allCases, id: \.self) { tab in
                            tabContent(tab)
                                .opacity(selectedTab == tab ? 1 : 0)
                                .allowsHitTesting(selectedTab == tab)
                                .accessibilityHidden(selectedTab != tab)
                        }
                    }
                } else {
                    TabView(selection: $selectedTab) {
                        ForEach(Tab.allCases, id: \.self) { tab in
                            tabContent(tab)
                                .toolbar(.hidden, for: .tabBar)
                                .tag(tab)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onPreferenceChange(SessionInputFocusKey.self) { sessionInputFocused = $0 }

            if !sessionInputFocused { bottomNavigation }
        }
        .tint(Color.summitOrange)
    }

    @ViewBuilder
    private func tabContent(_ tab: Tab) -> some View {
        switch tab {
        case .home:
            ContentView(openAnalytics: { selectedTab = .analytics }, openWorkouts: { selectedTab = .workouts }, openHistory: { selectedTab = .history })
        case .workouts:
            ContentView(plansOnly: true, openAnalytics: { selectedTab = .analytics }, openWorkouts: { selectedTab = .workouts })
        case .analytics:
            NavigationStack { AnalyticsView() }
        case .history:
            NavigationStack { HistoryView(showsCloseButton: false, openWorkouts: { selectedTab = .workouts }) }
        }
    }

    private var bottomNavigation: some View {
        return HStack(spacing: 0) {
            ForEach(Tab.allCases, id: \.self) { tab in
                let selected = selectedTab == tab
                Button { selectedTab = tab } label: {
                    VStack(spacing: 5) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 23, weight: selected ? .semibold : .regular))
                        Text(tab.title)
                            .font(HomeTheme.font(11, weight: selected ? "Medium" : "Regular", relativeTo: .caption2))
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    }
                    .foregroundStyle(selected ? HomeTheme.orange : HomeTheme.secondary)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 7)
        .padding(.bottom, 2)
        .frame(maxWidth: .infinity)
        .background(HomeTheme.surface)
        .overlay(alignment: .top) {
            Rectangle().fill(HomeTheme.divider.opacity(0.4)).frame(height: 0.5)
        }
    }
}

#if DEBUG
#Preview {
    MainTabView()
        .modelContainer(ModelContainer.preview)
        .environmentObject(PurchaseManager())
        .environmentObject(ClipboardStore())
}
#endif
