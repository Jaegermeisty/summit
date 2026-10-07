import SwiftUI

struct WorkoutFormPage<Content: View>: View {
    let title: String
    let subtitle: String
    let actionTitle: String
    let canSubmit: Bool
    let onCancel: () -> Void
    let onSubmit: () -> Void
    let content: () -> Content

    init(title: String, subtitle: String, actionTitle: String, canSubmit: Bool,
         onCancel: @escaping () -> Void, onSubmit: @escaping () -> Void,
         @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.actionTitle = actionTitle
        self.canSubmit = canSubmit
        self.onCancel = onCancel
        self.onSubmit = onSubmit
        self.content = content
    }

    var body: some View {
        ZStack {
            HomeCanvas()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    content()
                }
                .frame(maxWidth: 620)
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 28)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button(action: onSubmit) {
                Text(actionTitle)
            }
            .buttonStyle(HomePrimaryButtonStyle())
            .disabled(!canSubmit)
            .frame(maxWidth: 620)
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 10)
            .frame(maxWidth: .infinity)
            .background(HomeTheme.canvas)
            .overlay(alignment: .top) {
                HomeTheme.divider.opacity(0.55).frame(height: 0.5)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .tint(HomeTheme.link)
        .environment(\.colorScheme, .light)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(HomeTheme.font(34, weight: "Bold", relativeTo: .largeTitle))
                    .foregroundStyle(HomeTheme.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(subtitle)
                    .font(HomeTheme.font(15, relativeTo: .subheadline))
                    .foregroundStyle(HomeTheme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button(action: onCancel) {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(HomeTheme.ink)
                    .frame(width: 44, height: 44)
                    .background(HomeTheme.surface, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancel")
        }
        .padding(.bottom, 4)
    }
}

struct WorkoutFormCard<Content: View>: View {
    let title: String
    var helper: String? = nil
    let content: () -> Content

    init(title: String, helper: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.helper = helper
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(HomeTheme.font(17, weight: "Bold", relativeTo: .headline))
                .foregroundStyle(HomeTheme.ink)
            content()
            if let helper {
                Text(helper)
                    .font(HomeTheme.font(13, relativeTo: .caption))
                    .foregroundStyle(HomeTheme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(17)
        .frame(maxWidth: .infinity, alignment: .leading)
        .homeRaisedSurface()
    }
}

struct WorkoutFormDivider: View {
    var body: some View {
        HomeTheme.divider.opacity(0.7).frame(height: 0.5)
    }
}

extension View {
    func workoutFormInput(minHeight: CGFloat = 52) -> some View {
        self
            .font(HomeTheme.font(16, relativeTo: .body))
            .foregroundStyle(HomeTheme.ink)
            .tint(HomeTheme.link)
            .padding(.horizontal, 15)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
            .background(HomeTheme.quietSurface.opacity(0.65), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
