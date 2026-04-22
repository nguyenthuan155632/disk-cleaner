import SwiftUI

struct CategoryCardView: View {
    let category: Category
    let totalSize: Int64
    let itemCount: Int
    let isScanning: Bool
    let onTap: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    Text(category.icon)
                        .font(.title2)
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
                    .font(.caption)
                    .foregroundStyle(Theme.tertiaryText)

                if isScanning {
                    ProgressView()
                        .scaleEffect(0.7)
                        .frame(height: 28)
                } else if totalSize == 0 {
                    Text("Nothing to clean")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .frame(height: 28)
                } else {
                    Text(totalSize.formattedSize)
                        .font(.title2)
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
            .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
            .background(Theme.cardSurface)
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
}
