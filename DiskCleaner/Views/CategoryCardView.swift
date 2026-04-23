import SwiftUI

struct CategoryCardView: View {
    let category: Category
    let totalSize: Int64
    let itemCount: Int
    let isScanning: Bool
    let scanProgress: Double
    let onTap: () -> Void

    @State private var isHovered = false
    @State private var shimmerOffset: CGFloat = -200

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    Text(category.icon)
                        .font(.title)
                    Spacer()
                    Text(category.badge)
                        .font(.system(size: 10, weight: .medium))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Theme.badgeBlueBg)
                        .foregroundStyle(Theme.badgeBlue)
                        .clipShape(Capsule())
                }

                Text(category.rawValue)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.tertiaryText)

                if isScanning {
                    shimmerBar
                } else if totalSize == 0 {
                    Text("Nothing to clean")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .frame(height: 28)
                } else {
                    Text(totalSize.formattedSize)
                        .font(.title)
                        .fontWeight(.bold)
                        .foregroundStyle(Theme.sizeAccent)

                    Text("\(itemCount) items")
                        .font(.caption2)
                        .foregroundStyle(Theme.secondaryText)
                }

                Spacer(minLength: 0)

                if !isScanning && totalSize > 0 {
                    Text("View files →")
                        .font(.caption2)
                        .foregroundStyle(Theme.actionBlue)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 160, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        LinearGradient(
                            colors: isHovered
                                ? [Theme.cardSurface, Theme.gradientTop]
                                : [Theme.cardSurface, Theme.cardSurface],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isHovered ? Theme.actionBlue : Theme.cardBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(isScanning || totalSize == 0)
        .onHover { isHovered = $0 }
    }

    private var shimmerBar: some View {
        Capsule()
            .fill(Theme.cardBorder)
            .frame(height: 4)
            .overlay {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Theme.cardBorder, Theme.actionBlue.opacity(0.5), Theme.cardBorder],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .offset(x: shimmerOffset)
            }
            .frame(height: 28)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                    shimmerOffset = 200
                }
            }
    }
}