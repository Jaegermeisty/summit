import SwiftUI

extension View {
    func purchaseFeedback(_ notice: Binding<PurchaseNotice?>) -> some View {
        alert(
            notice.wrappedValue?.title ?? "Summit Pro",
            isPresented: Binding(
                get: { notice.wrappedValue != nil },
                set: { if !$0 { notice.wrappedValue = nil } }
            )
        ) {
            Button("OK", role: .cancel) { notice.wrappedValue = nil }
        } message: {
            Text(notice.wrappedValue?.message ?? "")
        }
    }
}
