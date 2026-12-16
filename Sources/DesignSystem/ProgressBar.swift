// Sources/DesignSystem/ProgressBar.swift — capsule progress bar that fills on appear.
import SwiftUI

struct ProgressBar: View {
    let progress: Double
    var height: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double = 0

    init(progress: Double, height: CGFloat = 8) {
        self.progress = progress
        self.height = height
    }

    private var target: Double {
        min(max(progress, 0), 1)
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Theme.track)
                Capsule()
                    .fill(Theme.accent)
                    .frame(width: proxy.size.width * shown)
            }
        }
        .frame(height: height)
        .onAppear {
            update(to: target)
        }
        .onChange(of: progress) { _, _ in
            update(to: target)
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Progress"))
        .accessibilityValue(Text("\(Int((target * 100).rounded())) percent"))
    }

    private func update(to value: Double) {
        if reduceMotion {
            shown = value
        } else {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                shown = value
            }
        }
    }
}

#Preview("Light") {
    VStack(spacing: Theme.Spacing.l) {
        ProgressBar(progress: 0.4)
        ProgressBar(progress: 1)
    }
    .padding(Theme.Spacing.xl)
    .background(Theme.background)
    .preferredColorScheme(.light)
}

#Preview("Dark") {
    VStack(spacing: Theme.Spacing.l) {
        ProgressBar(progress: 0.4)
        ProgressBar(progress: 1)
    }
    .padding(Theme.Spacing.xl)
    .background(Theme.background)
    .preferredColorScheme(.dark)
}
