import SwiftUI

/// The warm visual foundation, adopted by Home first. Legacy screens retain their palette.
enum HomeTheme {
    static let canvas = Color(hex: "#FAF4EB")
    static let quietSurface = Color(hex: "#F0E9DD")
    static let surface = Color(hex: "#FFFCF7")
    static let ink = Color(hex: "#1D201D")
    static let secondary = Color(hex: "#62645D")
    static let orange = Color(hex: "#FF7417")
    static let orangeLight = Color(hex: "#FFAA4D")
    static let actionInk = Color(hex: "#402511")
    static let link = Color(hex: "#A44512")
    static let peach = Color(hex: "#FBE8D2")
    static let divider = Color(hex: "#DED5C8")

    static func font(_ size: CGFloat, weight: String = "Regular", relativeTo style: Font.TextStyle = .body) -> Font {
        let systemWeight: Font.Weight = switch weight {
        case "Bold", "Heavy": .bold
        case "DemiBold": .semibold
        case "Medium": .medium
        default: .regular
        }
        return .custom("HelveticaNeue", size: size, relativeTo: style).weight(systemWeight)
    }
}

struct HomePrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(HomeTheme.font(20, weight: "Bold", relativeTo: .title3))
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 16)
            .padding(.vertical, 3)
            .background {
                RoundedRectangle(cornerRadius: 21, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: "#EA6A0B"), Color(hex: "#EF5900")], startPoint: .leading, endPoint: .trailing))
            }
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.5)
    }
}

/// The supplied transparent illustration retains its original aspect ratio.
/// A short bottom fade blends the artwork into the canvas without modifying the PNG.
struct AlpineLandscape: View {
    var body: some View {
        Image("HomeMountain")
            .resizable()
            .scaledToFit()
            .mask {
                LinearGradient(stops: [
                    .init(color: .white, location: 0),
                    .init(color: .white, location: 0.48),
                    .init(color: .white.opacity(0.70), location: 0.66),
                    .init(color: .clear, location: 0.88)
                ], startPoint: .top, endPoint: .bottom)
            }
            .mask {
                LinearGradient(stops: [
                    .init(color: .white, location: 0),
                    .init(color: .white, location: 0.78),
                    .init(color: .white.opacity(0.75), location: 0.88),
                    .init(color: .clear, location: 1)
                ], startPoint: .leading, endPoint: .trailing)
            }
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}

struct HomeCanvas: View {
    var body: some View {
        LinearGradient(colors: [Color(hex: "#FFF9F2"), HomeTheme.canvas, Color(hex: "#F7EDE0")], startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                RadialGradient(colors: [HomeTheme.peach.opacity(0.4), .clear], center: .topTrailing, startRadius: 0, endRadius: 350)
            }
            .ignoresSafeArea()
    }
}

extension View {
    func homeRaisedSurface() -> some View {
        background {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(HomeTheme.surface)
                .overlay {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.8), lineWidth: 0.7)
                }
                .shadow(color: Color(hex: "#9F7646").opacity(0.09), radius: 18, x: 0, y: 8)
        }
    }
}
