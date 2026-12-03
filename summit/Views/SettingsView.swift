//
//  SettingsView.swift
//  Summit
//
//  Created on 2026-02-10
//

import SwiftUI
import StoreKit

struct SettingsView: View {
    @EnvironmentObject private var purchaseManager: PurchaseManager
    @State private var purchaseNotice: PurchaseNotice?
    @Environment(\.dismiss) private var dismiss
    @AppStorage(WeightUnit.storageKey) private var weightUnitRaw: String = WeightUnit.kg.rawValue

    private var weightUnit: WeightUnit {
        WeightUnit(rawValue: weightUnitRaw) ?? .kg
    }

    private let privacyPolicyURL = URL(string: "https://jpventures.dev/summit/privacy/")!
    private let supportURL = URL(string: "mailto:mathias.jpventures@gmail.com")!

    var body: some View {
        ZStack {
            HomeCanvas()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header

                    settingsSection(title: "Home") {
                        NavigationLink {
                            HomePreferencesView()
                        } label: {
                            settingsRow("Name & weekly goal", icon: "person.crop.circle")
                        }
                        .buttonStyle(.plain)
                    }

                    settingsSection(title: "Units") {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(spacing: 12) {
                                settingIcon("scalemass")
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Weight units")
                                        .font(HomeTheme.font(16, weight: "DemiBold"))
                                        .foregroundStyle(HomeTheme.ink)
                                    Text("Used throughout your workouts")
                                        .font(HomeTheme.font(13, relativeTo: .caption))
                                        .foregroundStyle(HomeTheme.secondary)
                                }
                            }
                            unitPicker
                        }
                    }

                    settingsSection(title: "Membership") {
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: 12) {
                                settingIcon(purchaseManager.isPro ? "star.fill" : "person.crop.circle")
                                Text("Current plan")
                                    .font(HomeTheme.font(16, weight: "DemiBold"))
                                    .foregroundStyle(HomeTheme.ink)
                                Spacer(minLength: 4)
                                Text(purchaseManager.isPro ? "Pro" : "Free")
                                    .font(HomeTheme.font(14, weight: "DemiBold"))
                                    .foregroundStyle(purchaseManager.isPro ? HomeTheme.actionInk : HomeTheme.secondary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(purchaseManager.isPro ? HomeTheme.orange : HomeTheme.quietSurface, in: Capsule())
                            }

                            if !purchaseManager.isPro {
                                cardDivider
                                    .padding(.vertical, 13)
                                Button {
                                    Task { purchaseNotice = await purchaseManager.purchase() }
                                } label: {
                                    Text("Upgrade to Pro")
                                }
                                .buttonStyle(HomePrimaryButtonStyle())
                                .disabled(purchaseManager.isProcessing)
                                Text(purchaseManager.product.map { "\($0.displayPrice) · One-time purchase" } ?? "One-time purchase")
                                    .font(HomeTheme.font(12, relativeTo: .caption))
                                    .foregroundStyle(HomeTheme.secondary)
                                    .padding(.top, 9)
                                Button {
                                    Task { purchaseNotice = await purchaseManager.restorePurchases() }
                                } label: {
                                    HStack {
                                        Text("Restore purchase")
                                            .font(HomeTheme.font(15, weight: "DemiBold"))
                                        Spacer()
                                        Image(systemName: "arrow.clockwise")
                                    }
                                    .foregroundStyle(HomeTheme.link)
                                    .frame(minHeight: 44)
                                }
                                .buttonStyle(.plain)
                                .disabled(purchaseManager.isProcessing)
                            }
                        }
                    }

                    settingsSection(title: "Support & legal") {
                        VStack(spacing: 0) {
                            Link(destination: supportURL) {
                                settingsRow("Contact support", icon: "envelope", showsChevron: false)
                            }
                            cardDivider.padding(.leading, 50)
                            Link(destination: privacyPolicyURL) {
                                settingsRow("Privacy policy", icon: "hand.raised", showsChevron: false)
                            }
                        }
                    }

                    settingsSection(title: "About") {
                        HStack(spacing: 12) {
                            settingIcon("info.circle")
                            Text("Version")
                                .font(HomeTheme.font(15, weight: "Medium"))
                                .foregroundStyle(HomeTheme.ink)
                            Spacer()
                            Text(appVersion)
                                .font(HomeTheme.font(14, relativeTo: .subheadline))
                                .foregroundStyle(HomeTheme.secondary)
                        }
                        .frame(minHeight: 42)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 40)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .tint(HomeTheme.link)
        .environment(\.colorScheme, .light)
        .purchaseFeedback($purchaseNotice)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Settings")
                    .font(HomeTheme.font(34, weight: "Heavy", relativeTo: .largeTitle))
                    .foregroundStyle(HomeTheme.ink)
                Text("Make Summit work for you.")
                    .font(HomeTheme.font(15, relativeTo: .subheadline))
                    .foregroundStyle(HomeTheme.secondary)
            }
            Spacer(minLength: 0)
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(HomeTheme.ink)
                    .frame(width: 44, height: 44)
                    .background(HomeTheme.surface, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Done")
        }
        .padding(.bottom, 2)
    }

    private var unitPicker: some View {
        HStack(spacing: 4) {
            ForEach(WeightUnit.allCases) { unit in
                Button {
                    weightUnitRaw = unit.rawValue
                } label: {
                    Text(unit.symbol.uppercased())
                        .font(HomeTheme.font(15, weight: weightUnit == unit ? "DemiBold" : "Regular"))
                        .foregroundStyle(weightUnit == unit ? HomeTheme.link : HomeTheme.secondary)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(weightUnit == unit ? HomeTheme.surface : Color.clear)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(weightUnit == unit ? .isSelected : [])
            }
        }
        .padding(4)
        .background(HomeTheme.quietSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func settingsSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(HomeTheme.font(17, weight: "Bold", relativeTo: .headline))
                .foregroundStyle(HomeTheme.ink)
                .padding(.leading, 4)

            content()
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .homeRaisedSurface()
        }
    }

    private func settingsRow(_ title: String, icon: String, showsChevron: Bool = true) -> some View {
        HStack(spacing: 12) {
            settingIcon(icon)
            Text(title)
                .font(HomeTheme.font(15, weight: "Medium"))
                .foregroundStyle(HomeTheme.ink)
            Spacer(minLength: 4)
            Image(systemName: showsChevron ? "chevron.right" : "arrow.up.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(HomeTheme.secondary)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    private func settingIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(HomeTheme.link)
            .frame(width: 38, height: 38)
            .background(HomeTheme.peach.opacity(0.7), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityHidden(true)
    }

    private var cardDivider: some View {
        HomeTheme.divider.opacity(0.65).frame(height: 0.5)
    }

    private var appVersion: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        SettingsView()
            .environmentObject(PurchaseManager())
    }
}
#endif
