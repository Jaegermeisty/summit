import SwiftUI
import SwiftData
import UIKit

@main
struct summitApp: App {
    @StateObject private var clipboard = ClipboardStore()
    @StateObject private var purchaseManager = PurchaseManager()

    init() {
        let tableView = UITableView.appearance()
        tableView.separatorStyle = .none
        tableView.separatorColor = .clear
        tableView.backgroundColor = .clear
        UITableViewCell.appearance().backgroundColor = .clear
    }

    private var appContainer: ModelContainer {
        #if SUMMIT_SCREENSHOTS
        ScreenshotFixture.container
        #else
        ModelContainer.shared
        #endif
    }

    var body: some Scene {
        WindowGroup {
            #if SUMMIT_SCREENSHOTS
            ScreenshotRootView()
                .defaultAppStorage(ScreenshotFixture.defaults)
            #else
            MainTabView()
            #endif
        }
        .modelContainer(appContainer)
        .environmentObject(clipboard)
        .environmentObject(purchaseManager)
    }
}
