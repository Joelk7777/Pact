import SwiftUI

struct CoinBalance: View {
    @Environment(PracticeStore.self) var store
    var body: some View {
        HStack(spacing: 6) {
            Image("PactToken")
                .renderingMode(.original)
                .resizable()
                .scaledToFit()
                .frame(width: 26, height: 26)
                .accessibilityHidden(true)
            Text(store.state.map { String($0.coins) } ?? "—")
                .font(.subheadline.bold())
                .monospacedDigit()
                .foregroundStyle(Ink.text)
        }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(store.state.map { "\($0.coins) coins" } ?? "Balance unavailable")
    }
}
