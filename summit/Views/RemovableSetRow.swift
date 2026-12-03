import SwiftUI

/// ScrollView rows need their own horizontal reveal; native swipeActions only work in List.
struct RemovableSetRow<Content: View>: View {
    let canRemove: Bool
    let label: String
    let onRemove: () -> Void
    @ViewBuilder let content: () -> Content
    @State private var offset: CGFloat = 0

    var body: some View {
        ZStack(alignment: .trailing) {
            if offset < 0 {
                Button(role: .destructive, action: remove) {
                    Image(systemName: "trash").font(.system(size: 20))
                        .foregroundStyle(.white).frame(width: 72).frame(maxHeight: .infinity)
                        .background(.red, in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain).accessibilityLabel(label)
            }
            content().background(HomeTheme.surface).offset(x: offset)
        }
        .clipped()
        .simultaneousGesture(DragGesture(minimumDistance: 20)
            .onChanged { value in
                guard canRemove, abs(value.translation.width) > abs(value.translation.height) else { return }
                offset = min(0, max(-80, value.translation.width))
            }
            .onEnded { value in
                withAnimation(.easeOut(duration: 0.18)) {
                    offset = canRemove && abs(value.translation.width) > abs(value.translation.height) && value.translation.width < -35 ? -80 : 0
                }
            })
        .contextMenu {
            Button("Remove set", systemImage: "trash", role: .destructive, action: remove).disabled(!canRemove)
        }
        .accessibilityActions { if canRemove { Button("Remove set", action: remove) } }
        .onChange(of: canRemove) { _, allowed in if !allowed { offset = 0 } }
    }
    private func remove() { offset = 0; onRemove() }
}
