import SwiftUI

struct NameWelcomeView: View {
    @AppStorage("homeDisplayName") private var displayName = ""
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var nameDraft = ""
    @FocusState private var nameFocused: Bool

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                if geometry.size.width >= 760 && !dynamicTypeSize.isAccessibilitySize {
                    let contentWidth = min(geometry.size.width - 96, 1260)
                    let columnWidth = (contentWidth - 44) / 2
                    HStack(alignment: .center, spacing: 44) {
                        VStack(alignment: .leading, spacing: 0) {
                            welcomeHeading
                            nameForm.padding(.top, 36)
                            continueButton.padding(.top, 36)
                        }
                        .frame(width: columnWidth, alignment: .leading)
                        mascotScene
                            .frame(width: columnWidth, height: min(geometry.size.height * 0.48, 420))
                    }
                    .frame(width: contentWidth)
                    .padding(.horizontal, 48)
                    .padding(.top, min(geometry.size.height * 0.08, 80))
                    .frame(maxWidth: .infinity, minHeight: geometry.size.height, alignment: .top)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        welcomeHeading
                        if !dynamicTypeSize.isAccessibilitySize {
                            mascotScene
                                .frame(height: min(max(geometry.size.height * 0.32, 220), 280))
                                .padding(.top, 26)
                        }
                        nameForm.padding(.top, 28)
                        Spacer(minLength: 28)
                        continueButton.padding(.bottom, dynamicTypeSize.isAccessibilitySize ? 16 : 24)
                        if dynamicTypeSize.isAccessibilitySize {
                            mascotScene
                                .frame(height: 155)
                                .padding(.bottom, 24)
                        }
                    }
                    .frame(maxWidth: 480)
                    .frame(minHeight: geometry.size.height, alignment: .top)
                    .padding(.horizontal, 24)
                    .frame(maxWidth: .infinity)
                }
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .background(HomeCanvas())
        .environment(\.colorScheme, .light)
    }

    private var welcomeHeading: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Summit")
                .font(.custom("AvenirNext-HeavyItalic", size: 28, relativeTo: .title))
                .foregroundStyle(HomeTheme.orange)
                .accessibilityAddTraits(.isHeader)
            Text("Let's get to\nknow you.")
                .font(HomeTheme.font(41, weight: "Bold", relativeTo: .largeTitle))
                .foregroundStyle(HomeTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 30)
            Text("First things first: what should we call you?")
                .font(HomeTheme.font(17, relativeTo: .body))
                .foregroundStyle(HomeTheme.secondary)
                .padding(.top, 10)
        }
    }

    private var nameForm: some View {
        VStack(alignment: .leading, spacing: 11) {
            Text("YOUR NAME")
                .font(HomeTheme.font(12, weight: "Bold", relativeTo: .caption))
                .tracking(1.7)
                .foregroundStyle(HomeTheme.link)
            TextField("First name", text: $nameDraft)
                .font(HomeTheme.font(22, weight: "DemiBold", relativeTo: .title2))
                .foregroundStyle(HomeTheme.ink)
                .textContentType(.givenName)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($nameFocused)
                .onSubmit(saveName)
                .onChange(of: nameDraft) { _, newValue in
                    let normalized = HomeDisplayNamePolicy.normalized(newValue)
                    if normalized != newValue { nameDraft = normalized }
                }
                .padding(.horizontal, 18)
                .frame(height: 62)
                .background(HomeTheme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(nameFocused ? HomeTheme.orange : HomeTheme.divider, lineWidth: nameFocused ? 2 : 1)
                }
                .accessibilityHint("One word, up to 15 characters")
            HStack {
                Text("One word, up to 15 characters")
                Spacer()
                Text("\(nameDraft.count)/15").monospacedDigit()
            }
            .font(HomeTheme.font(12, relativeTo: .caption))
            .foregroundStyle(HomeTheme.secondary)
        }
    }

    private var continueButton: some View {
        Button(action: saveName) {
            HStack {
                Spacer()
                Text("Continue")
                Image(systemName: "arrow.right")
                    .font(.system(size: 17, weight: .semibold))
                Spacer()
            }
        }
        .buttonStyle(HomePrimaryButtonStyle())
        .disabled(nameDraft.isEmpty)
    }

    private var mascotScene: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            let imageWidth = min(height * 0.91, width * 0.72)
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: "#FFF1DE"), Color(hex: "#F9DDB9")], startPoint: .topLeading, endPoint: .bottomTrailing))

                Circle()
                    .fill(Color.white.opacity(0.56))
                    .frame(width: height * 0.86, height: height * 0.86)
                    .position(x: width * 0.70, y: height * 0.37)

                NameWelcomeRidge()
                    .fill(Color(hex: "#F6B66C"))
                    .frame(height: height * 0.35)

                NameWelcomeRidge()
                    .fill(Color(hex: "#E99A51"))
                    .frame(height: height * 0.18)
                    .scaleEffect(x: -1, y: 1)

                Image("NameMascot")
                    .resizable()
                    .scaledToFit()
                    .frame(width: imageWidth, height: imageWidth)
                    .offset(x: width * 0.10, y: height * 0.015)
                    .accessibilityHidden(true)

                Text("HI THERE!")
                    .font(HomeTheme.font(12, weight: "Bold", relativeTo: .caption))
                    .tracking(1.4)
                    .foregroundStyle(HomeTheme.link)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 11)
                    .background(HomeTheme.surface, in: Capsule())
                    .rotationEffect(.degrees(-6))
                    .position(x: width * 0.23, y: height * 0.25)
            }
            .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.8), lineWidth: 1)
            }
        }
        .accessibilityHidden(true)
    }

    private func saveName() {
        let name = HomeDisplayNamePolicy.normalized(nameDraft)
        guard !name.isEmpty else { return }
        nameFocused = false
        displayName = name
    }
}

private struct NameWelcomeRidge: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: 0, y: rect.height * 0.58))
            path.addCurve(to: CGPoint(x: rect.width, y: rect.height * 0.34),
                          control1: CGPoint(x: rect.width * 0.28, y: -rect.height * 0.40),
                          control2: CGPoint(x: rect.width * 0.68, y: rect.height * 0.90))
            path.addLine(to: CGPoint(x: rect.width, y: rect.height))
            path.addLine(to: CGPoint(x: 0, y: rect.height))
            path.closeSubpath()
        }
    }
}

#if DEBUG
#Preview {
    NameWelcomeView()
}
#endif
